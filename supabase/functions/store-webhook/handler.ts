/**
 * The store-webhook request pipeline (ADR 0241): RevenueCat's webhook is a trigger. A call carrying
 * the Authorization value kept in Vault reads the user's current entitlements from RevenueCat's REST
 * API and sets or ends the user's store grant to match; the RevenueCat app user id is the Supabase
 * user id. A failure answers non-200, so RevenueCat retries; an unknown user or an event to ignore
 * answers 200.
 *
 * What an event says of a refund, or of a purchase, is kept by order number before the reads, which
 * ask for it (ADR 0359); a value of the event sets no plan otherwise.
 *
 * Every payment the reads and the event tell of is then recorded (ADR 0365). A record that fails
 * takes no plan back: a webhook answers non-200, so RevenueCat sends it again, and a later read
 * writes it.
 */

import {
  authenticate,
  type SupabaseDeps,
  SupabaseError,
} from "../_shared/auth.ts";
import { same } from "../_shared/same.ts";
import type { Config } from "./config.ts";
import {
  type Entitlement,
  read,
  RevenueCatError,
  sameEntitlement,
} from "./revenuecat.ts";
import {
  eventPayments,
  type Found,
  type Payment,
  subscriptionPayments,
} from "./payments.ts";
import { saidOf } from "./purchases.ts";
import {
  type Applied,
  apply,
  begin,
  keepSaid,
  purchases,
  record,
  secrets,
} from "./store.ts";

/** How a request ended; a refusal's body carries the same code. */
export type Outcome =
  | "applied"
  | "ignored"
  | "no_user"
  | "unauthorized"
  | "rate_limited"
  | "method_not_allowed"
  | "not_configured"
  | "unavailable"
  | "internal";

/**
 * What became of the payments of a request: written; not written by the database; or one passed over
 * for lacking its date of payment.
 */
export type Recorded = "saved" | "failed" | "unreadable";

/**
 * The one line logged per request: the outcome, the result when one was applied, and what became of
 * the payments when there were any. Never an id, a secret or a value of a payment.
 */
export type LogEntry = {
  readonly outcome: Outcome;
  readonly result?: string;
  readonly record?: Recorded;
};

export type HandlerDeps = {
  readonly config: Config;
  readonly fetch: typeof fetch;
  readonly log: (entry: LogEntry) => void;
};

export function status(outcome: Outcome): number {
  switch (outcome) {
    case "applied":
    case "ignored":
    case "no_user":
      return 200;
    case "unauthorized":
      return 401;
    case "rate_limited":
      return 429;
    case "method_not_allowed":
      return 405;
    case "internal":
      return 500;
    case "unavailable":
      return 502;
    case "not_configured":
      return 503;
  }
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** The Supabase user ids an event concerns, none for any other body or event. */
function usersOf(body: unknown): string[] {
  if (typeof body !== "object" || body === null || !("event" in body)) {
    return [];
  }
  const event = body.event;
  if (typeof event !== "object" || event === null || !("type" in event)) {
    return [];
  }
  if (event.type === "TEST") return [];
  // A TRANSFER names no app_user_id: the entitlement moved from one set of ids to another.
  const named: unknown[] = event.type === "TRANSFER"
    ? [
      ..."transferred_from" in event && Array.isArray(event.transferred_from)
        ? event.transferred_from
        : [],
      ..."transferred_to" in event && Array.isArray(event.transferred_to)
        ? event.transferred_to
        : [],
    ]
    // A purchase made before the user was named is an anonymous id's, the user's among its others.
    : [
      "app_user_id" in event ? event.app_user_id : null,
      "original_app_user_id" in event ? event.original_app_user_id : null,
      ..."aliases" in event && Array.isArray(event.aliases)
        ? event.aliases
        : [],
    ];
  const ids = named.filter((id): id is string =>
    typeof id === "string" && UUID.test(id)
  ).map((id) => id.toLowerCase());
  return [...new Set(ids)];
}

type Result = LogEntry;

export function createHandler(
  deps: HandlerDeps,
): (request: Request) => Promise<Response> {
  return async (request) => {
    let ended: Result;
    try {
      ended = await handle(request, deps);
    } catch (error) {
      deps.log({ outcome: "internal" });
      throw error;
    }
    deps.log(ended);
    const body = ended.result === undefined
      ? { outcome: ended.outcome }
      : { outcome: ended.outcome, result: ended.result };
    return Response.json(body, {
      status: status(ended.outcome),
      headers: ended.outcome === "rate_limited" ? { "Retry-After": "600" } : {},
    });
  };
}

async function handle(request: Request, deps: HandlerDeps): Promise<Result> {
  if (request.method !== "POST") return { outcome: "method_not_allowed" };
  const config = deps.config;
  if (config.kind === "not_configured") return { outcome: "not_configured" };
  const supabase: SupabaseDeps = {
    url: config.supabaseUrl,
    serviceRoleKey: config.serviceRoleKey,
    fetch: deps.fetch,
  };
  const sync = new URL(request.url).pathname.endsWith("/sync");
  try {
    if (sync) return await syncCaller(request, deps, supabase);
    const vault = await secrets(supabase);
    // The same comparison whether or not the value is set, so neither time nor answer tells them apart.
    const matches = await same(
      request.headers.get("Authorization") ?? "",
      vault.webhookAuthorization ?? "",
    );
    if (!matches || vault.webhookAuthorization === null) {
      return { outcome: "unauthorized" };
    }
    const body: unknown = await request.json().catch(() => null);
    const userIds = usersOf(body);
    if (userIds.length === 0) return { outcome: "ignored" };
    if (vault.apiKey === null) return { outcome: "not_configured" };
    // Before the reads, which then tell the refunded purchase from the others.
    const said = saidOf(body);
    if (said !== null) await keepSaid(userIds, said, supabase);
    const ended = await converge(
      userIds,
      vault.apiKey,
      deps,
      supabase,
      eventPayments(body),
    );
    // RevenueCat sends the event again, and with it the amount no later read says.
    return ended.record === "failed"
      ? { ...ended, outcome: "unavailable" }
      : ended;
  } catch (error) {
    if (error instanceof SupabaseError || error instanceof RevenueCatError) {
      return { outcome: "unavailable" };
    }
    throw error;
  }
}

/** How many entitlements one call applies for a user before it leaves the rest to a retry. */
const ROUNDS = 3;

/**
 * Reads every user's current entitlements, applies them all, then reads them all again, and goes on
 * with those whose read differs from what was applied. A failed first read changes no grant; a later
 * one fails only once every user has been applied, so no user of a transfer waits on another's read.
 * Either answers non-200, and RevenueCat retries.
 *
 * Two calls for one user may apply in another order than they read; the last to apply reads after
 * it, so an older read never stays. Answers each user's last change, or `unchanged`.
 *
 * Once the plans are applied, the payments every read told of are recorded with those of [event].
 */
async function converge(
  userIds: readonly string[],
  apiKey: string,
  deps: HandlerDeps,
  supabase: SupabaseDeps,
  event: Found = { payments: [], unreadable: false },
): Promise<Result> {
  const paid = new Map<string, Payment[]>(
    userIds.map((userId) => [userId, []]),
  );
  let unreadable = event.unreadable;
  const readOf = (userId: string) =>
    read(
      userId,
      apiKey,
      deps.fetch,
      (orderNumbers) => purchases(userId, orderNumbers, supabase),
      (subscriptions) => {
        const found = subscriptionPayments(subscriptions);
        paid.get(userId)?.push(...found.payments);
        unreadable ||= found.unreadable;
      },
    );
  let pending = new Map<string, Entitlement>();
  for (const userId of userIds) {
    pending.set(userId, await readOf(userId));
  }
  const results = new Map<string, Applied>();
  for (let round = 0; round < ROUNDS && pending.size > 0; round++) {
    for (const [userId, entitlement] of pending) {
      const applied = await applyTo(userId, entitlement, supabase);
      if (applied === "no_user") pending.delete(userId);
      else if (applied !== "unchanged" || !results.has(userId)) {
        results.set(userId, applied);
      }
    }
    const changed = new Map<string, Entitlement>();
    for (const [userId, entitlement] of pending) {
      const latest = await readOf(userId);
      if (!sameEntitlement(latest, entitlement)) changed.set(userId, latest);
    }
    pending = changed;
  }
  const recorded = await keep(paid, event.payments, supabase) ??
    (unreadable ? "unreadable" : undefined);
  if (pending.size > 0) {
    throw new RevenueCatError("RevenueCat's answer kept changing");
  }
  const ended: Result = results.size === 0
    ? { outcome: "no_user" }
    : { outcome: "applied", result: [...results.values()].join(",") };
  return recorded === undefined ? ended : { ...ended, record: recorded };
}

/**
 * Records each user's payments as [paid] read them, then those of the event, which fill in what a
 * read lacks. Every user named is tried, a deleted one too, whose kept rows a refund still marks.
 * Undefined when there was no payment.
 */
async function keep(
  paid: ReadonlyMap<string, readonly Payment[]>,
  event: readonly Payment[],
  supabase: SupabaseDeps,
): Promise<"saved" | "failed" | undefined> {
  let recorded: "saved" | "failed" | undefined;
  for (const [userId, read] of paid) {
    const payments = [...read, ...event];
    if (payments.length === 0) continue;
    try {
      await record(userId, payments, supabase);
      recorded ??= "saved";
    } catch (error) {
      if (!(error instanceof SupabaseError)) throw error;
      recorded = "failed";
    }
  }
  return recorded;
}

const applyTo = (
  userId: string,
  entitlement: Entitlement,
  supabase: SupabaseDeps,
): Promise<Applied> =>
  entitlement.plan === null
    ? apply(userId, null, null, false, supabase)
    : apply(
      userId,
      entitlement.plan,
      entitlement.endsAt,
      entitlement.renews,
      supabase,
    );

/**
 * The sync route: the signed-in caller's own entitlements, read and applied as a webhook for them
 * would. The session is verified here, the body is never read, and no id but the caller's is used.
 */
async function syncCaller(
  request: Request,
  deps: HandlerDeps,
  supabase: SupabaseDeps,
): Promise<Result> {
  const userId = await authenticate(
    request.headers.get("Authorization"),
    supabase,
  );
  if (userId === null) return { outcome: "unauthorized" };
  if (!await begin(userId, supabase)) return { outcome: "rate_limited" };
  const vault = await secrets(supabase);
  if (vault.apiKey === null) return { outcome: "not_configured" };
  return await converge([userId], vault.apiKey, deps, supabase);
}
