/** The extract-cards request pipeline and the mapping from each outcome to an HTTP status. */

import type { Card } from "./cards.ts";
import type { Config } from "./config.ts";
import {
  type Cursor,
  type CursorToken,
  encodeCursor,
  lastFronts,
  MAX_CONTINUATIONS,
  MAX_PHOTO_CARDS,
  type ReadOn,
  readOn,
  readsOn,
} from "./continuation.ts";
import {
  type Attempt,
  CARD_LIST,
  CARD_LIST_AND_UNREAD,
  extractCards,
  type Extraction,
  type ModelId,
  REREAD_MAX_OUTPUT_TOKENS,
  type Usage,
} from "./model.ts";
import type { Keys } from "../_shared/keys.ts";
import { NO_PROVIDER } from "../_shared/openrouter.ts";
import { photoMark } from "../_shared/photo_mark.ts";
import type { Provider } from "./providers.ts";
import { type ExtractRequest, imageBytes, parseRequest } from "./request.ts";
import {
  saveDraft,
  saveKey,
  type SettingsOutcome,
  settingsStatus,
} from "./settings.ts";
import { authenticate, type UserId } from "../_shared/auth.ts";
import {
  type AttemptFailure,
  beginExtraction,
  beginReread,
  finishExtraction,
  finishReread,
  giveBackExtraction,
  markPhoto,
  openCardSet,
  type Period,
  photoReadsOn,
  type Plan,
  recordResumed,
  resumeExtraction,
  type Tokens,
  userSuspended,
} from "./supabase.ts";
import type { Unread } from "./unread.ts";

/** How a request ended; the error body carries the same code, for the app to show. */
export type Outcome =
  | "ok"
  | "method_not_allowed"
  | "not_configured"
  | "unauthenticated"
  | "suspended"
  | "bad_request"
  | "too_large"
  | "unsupported_type"
  | "rate_limited"
  | "unavailable"
  | "cursor_expired"
  | "not_open"
  | "set_not_found"
  | "other_photo"
  | "reread_done"
  | "reread_expired"
  | "reread_limit"
  | "month_limit"
  | "busy"
  | "no_cards"
  | "model_error"
  | "internal";

/**
 * The one line logged per request. It carries these fields only: never the image, the
 * cards, the token, or a configuration value.
 */
export type LogEntry = {
  readonly user_id: UserId | null;
  /** The caller's plan, or null when it was not read. */
  readonly plan: Plan | null;
  /** The provider of the calls made, or null when none was. */
  readonly provider: Provider | null;
  /** The model of the call made, or null when none was. */
  readonly model: string | null;
  /** The id of the prompt version the call was made with, or null when none was made. */
  readonly prompt_version: number | null;
  readonly latency_ms: number;
  /** The call's usage; null when it made none or reported none. */
  readonly prompt_tokens: number | null;
  readonly completion_tokens: number | null;
  /** The reply's cards dropped for breaking a rule; null when no reply was read as the schema's. */
  readonly dropped_cards: number | null;
  /** Whether the photo's outcome was recorded; null when no photo was counted. */
  readonly outcome_recorded: boolean | null;
  /** Whether a photo answered too late was given back, or null when none had to be. */
  readonly given_back: boolean | null;
  /** Whether the request asked to read a photo again. */
  readonly reread: boolean;
  /** Present when OpenRouter found no provider meeting the request's terms. */
  readonly provider_error?: typeof NO_PROVIDER;
  readonly outcome: Outcome;
};

/** The one line logged per settings request: which, by whom, and how it ended; never a key. */
export type SettingsLogEntry = {
  readonly settings: "key" | "configuration";
  readonly outcome: SettingsOutcome["kind"] | "internal";
};

export type HandlerDeps = {
  readonly config: Config;
  readonly fetch: typeof fetch;
  readonly log: (entry: LogEntry | SettingsLogEntry) => void;
  /** The providers' keys, `vaultKeys` when deployed. */
  readonly keys: Keys;
  /** Milliseconds from a monotonic clock. */
  readonly now: () => number;
  /** How long the model call may take before it is a model error. */
  readonly modelTimeoutMs: number;
  /** A new cursor's token, `newCursorToken` when deployed. */
  readonly newToken: () => CursorToken;
};

/**
 * How long into a request a failed model call may still be retried (ADR 0130): a retry starting
 * by then ends, at the 60 s model timeout, by about 135 s, under the Edge Function's 150 s request
 * idle timeout and free plan's wall clock (`supabase.com/docs/guides/functions/limits`).
 */
export const RETRY_START_LIMIT_MS = 75_000;

export function status(outcome: Outcome): number {
  switch (outcome) {
    case "ok":
      return 200;
    case "bad_request":
      return 400;
    case "unauthenticated":
      return 401;
    case "suspended":
    case "not_open":
      return 403;
    case "set_not_found":
      return 404;
    case "method_not_allowed":
      return 405;
    case "other_photo":
    case "reread_done":
      return 409;
    case "too_large":
      return 413;
    case "unsupported_type":
      return 415;
    case "no_cards":
      return 422;
    case "cursor_expired":
    case "reread_expired":
      return 410;
    case "rate_limited":
    case "reread_limit":
    case "month_limit":
    case "busy":
      return 429;
    case "internal":
      return 500;
    case "model_error":
      return 502;
    case "not_configured":
    case "unavailable":
      return 503;
  }
}

type Result = {
  readonly outcome: Outcome;
  readonly userId: UserId | null;
  readonly plan?: Plan;
  readonly provider?: Provider;
  readonly promptVersion?: number;
  /** The photo limit and its period, which a `rate_limited` answer states. */
  readonly limit?: { readonly photos: number; readonly period: Period };
  /** The limit of photos read again and its period, which a `reread_limit` answer states. */
  readonly rereadLimit?: { readonly limit: number; readonly period: Period };
  /** Whether the request asked to read a photo again. */
  readonly reread?: boolean;
  /** How many more photos may be read again this month, null for no limit, once one was. */
  readonly rereadsLeft?: number | null;
  readonly attempts: readonly Attempt[];
  readonly cards?: readonly Card[];
  /** The set the cards are of, null when it could not be named. */
  readonly setId?: string | null;
  /** The places of the photo not read, when the request asked for them. */
  readonly unread?: readonly Unread[];
  /** Whether the page was left unread past the answered cards, so the photo was read in part. */
  readonly partial?: boolean;
  /** Whether the page is known to go on and is read no further this month (ADR 0316). */
  readonly stopped?: boolean;
  /** Where a later request goes on reading the photo, when it may. */
  readonly cursor?: Cursor;
  /** How many of the reply's cards were dropped, when a reply was read as the schema's. */
  readonly dropped?: number;
  /** Whether the counted photo's outcome was recorded. */
  readonly recorded?: boolean;
  /** The usage row of the photo this request counted. */
  readonly usageId?: number;
};

/**
 * Cloudflare answers 524 in the function's place once 100 s pass without a response, so a counted
 * photo whose answer is ready later than this never reaches the caller and is given back
 * (ADR 0268). It holds while the answer is one plain response.
 */
const PROXY_ANSWER_LIMIT_MS = 100_000;

export function createHandler(
  deps: HandlerDeps,
): (request: Request) => Promise<Response> {
  return async (request) => {
    const route = new URL(request.url).pathname.match(
      /\/settings\/(key|configuration)$/,
    )?.[1];
    if (route === "key" || route === "configuration") {
      return await settings(request, route, deps);
    }
    const started = deps.now();
    let result: Result;
    try {
      result = await handle(request, deps, started);
    } catch (error) {
      log(deps, started, { outcome: "internal", userId: null, attempts: [] });
      throw error;
    }
    const givenBack = await giveBack(deps, started, result);
    log(deps, started, result, givenBack);
    return Response.json(bodyOf(result), { status: status(result.outcome) });
  };
}

function bodyOf(result: Result): unknown {
  const unread = result.unread === undefined ? {} : { unread: result.unread };
  switch (result.outcome) {
    case "ok":
      return {
        cards: result.cards,
        partial: result.partial ?? false,
        ...(result.stopped === true ? { stopped: true } : {}),
        ...(typeof result.setId === "string" ? { set_id: result.setId } : {}),
        ...(result.cursor === undefined
          ? {}
          : { cursor: encodeCursor(result.cursor) }),
        ...(result.rereadsLeft === undefined
          ? {}
          : { rereads: { left_month: result.rereadsLeft } }),
        ...unread,
      };
    case "no_cards":
      return { error: result.outcome, ...unread };
    case "rate_limited":
      return {
        error: result.outcome,
        photo_limit: result.limit?.photos,
        period: result.limit?.period,
      };
    case "reread_limit":
      return { error: result.outcome, ...result.rereadLimit };
    default:
      return { error: result.outcome };
  }
}

/** Whether a photo answered too late was given back, or null when none had to be. */
async function giveBack(
  deps: HandlerDeps,
  started: number,
  result: Result,
): Promise<boolean | null> {
  if (
    result.usageId === undefined || deps.config.kind === "not_configured" ||
    deps.now() - started <= PROXY_ANSWER_LIMIT_MS
  ) {
    return null;
  }
  return await giveBackExtraction(result.usageId, {
    url: deps.config.supabaseUrl,
    serviceRoleKey: deps.config.serviceRoleKey,
    fetch: deps.fetch,
  });
}

async function handle(
  request: Request,
  deps: HandlerDeps,
  started: number,
): Promise<Result> {
  const refused = (outcome: Outcome, userId: UserId | null = null): Result => ({
    outcome,
    userId,
    attempts: [],
  });
  if (request.method !== "POST") return refused("method_not_allowed");
  const config = deps.config;
  if (config.kind === "not_configured") return refused("not_configured");

  const supabase = {
    url: config.supabaseUrl,
    serviceRoleKey: config.serviceRoleKey,
    fetch: deps.fetch,
  };
  const userId = await authenticate(
    request.headers.get("Authorization"),
    supabase,
  );
  if (userId === null) return refused("unauthenticated");

  const parsed = await parseRequest(request.body);
  if (!parsed.ok) return refused(parsed.failure, userId);
  if (await userSuspended(userId, supabase)) {
    return refused("suspended", userId);
  }
  if (parsed.request.cursor !== null) {
    return await resume(parsed.request, parsed.request.cursor, userId, {
      deps,
      config,
      started,
      supabase,
    });
  }
  const mark = await photoMark(
    config.serviceRoleKey,
    userId,
    imageBytes(parsed.request.image),
  );
  if (parsed.request.reread !== null) {
    const again = await reread(
      parsed.request,
      parsed.request.reread,
      mark,
      userId,
      { deps, supabase },
    );
    return { ...again, reread: true };
  }
  const start = await beginExtraction(
    userId,
    parsed.request.configuration,
    supabase,
  );
  if (start.kind === "not_configured") return refused("not_configured", userId);
  if (start.kind === "unavailable") {
    return { ...refused("unavailable", userId), plan: start.plan };
  }
  if (start.kind === "rate_limited") {
    return {
      outcome: "rate_limited",
      userId,
      plan: start.plan,
      limit: { photos: start.photoLimit, period: start.period },
      attempts: [],
    };
  }
  const plan = start.plan;
  const promptVersion = start.prompt.versionId;
  await markPhoto(start.usageId, mark, supabase);
  const apiKey = await deps.keys.get(start.provider);
  // Only a key removed since begin_extraction read it; with no outcome, the photo stops counting
  // after 5 minutes (ADR 0309).
  if (apiKey === null) {
    return {
      ...refused("unavailable", userId),
      plan,
      usageId: start.usageId,
    };
  }

  const extract = caller(parsed.request, start, apiKey, deps);
  const first = await extract();
  const firstFailure = failureOf(first);
  // A retry starts only early enough to end, at its own timeout, inside the Edge Function's limit.
  const retry = firstFailure !== null && mayStart(deps, started);
  const extraction = retry ? await extract() : first;
  const lastFailure = failureOf(extraction);
  const firstRead = extraction.kind === "cards" ? extraction.cards : [];
  const read = extraction.kind === "cards" ||
      extraction.kind === "invalid_output"
    ? extraction
    : null;
  // A cut reply, or a whole one of many cards, is read on after its last card, in this request
  // while time allows (ADR 0138) and the month's cost of the user's photos does (ADR 0316).
  const goesOn = extraction.kind === "cards" &&
    readsOn(extraction.cut, extraction.cards.length);
  const held = goesOn && !await photoReadsOn(userId, supabase);
  const on: ReadOn | null = goesOn && !held
    ? await readOn(extract, {
      read: firstRead.length,
      fronts: lastFronts(firstRead.map((card) => card.front)),
      calls: MAX_CONTINUATIONS,
    }, () => mayStart(deps, started))
    : null;
  const cards = [...firstRead, ...(on?.cards ?? [])];
  // A whole reply of many cards is read on only to make sure, so held there it is not known cut.
  const stopped = held && read?.cut === true;
  const partial = stopped || (on !== null && !on.done);
  const token = on !== null && !on.done && cards.length < MAX_PHOTO_CARDS &&
      on.calls < MAX_CONTINUATIONS
    ? deps.newToken()
    : null;
  const dropped = (read?.dropped.length ?? 0) + (on?.dropped.length ?? 0);
  const attempts = [
    ...(retry ? first.attempts : []),
    ...extraction.attempts,
    ...(on?.attempts ?? []),
  ];
  const recorded = await finishExtraction(start.usageId, {
    outcome: extraction.kind === "cards" ? "ok" : extraction.kind,
    attempts: retry ? 2 : 1,
    latencyMs: deps.now() - started,
    cardsReturned: cards.length,
    cardsDropped: dropped,
    failures: [
      ...(retry && firstFailure !== null ? [firstFailure] : []),
      ...(lastFailure === null ? [] : [lastFailure]),
    ],
    truncated: extraction.kind === "cards" ? partial : read?.cut ?? false,
    stopped,
    continuations: on?.calls ?? 0,
    cursor: token,
    tokens: tokensOf(attempts),
  }, supabase);
  const served = {
    userId,
    usageId: start.usageId,
    plan,
    provider: start.provider,
    promptVersion,
    attempts,
    recorded,
  };
  switch (extraction.kind) {
    case "cards":
      return {
        outcome: "ok",
        ...served,
        cards,
        setId: await openCardSet(start.usageId, supabase),
        unread: extraction.unread,
        partial,
        stopped,
        ...offered(token, recorded, cards.map((card) => card.front)),
        dropped,
      };
    case "no_cards":
      return {
        outcome: "no_cards",
        ...served,
        unread: extraction.unread,
        dropped: 0,
      };
    case "invalid_output":
      return {
        outcome: "model_error",
        ...served,
        ...(dropped === 0 ? {} : { dropped }),
      };
    case "model_error":
      return { outcome: "model_error", ...served };
  }
}

/**
 * A request that goes on reading a photo from [cursor] (ADR 0138), by the model and prompt version
 * of its first read; the photo is not counted again.
 */
async function resume(
  request: ExtractRequest,
  cursor: Cursor,
  userId: UserId,
  context: {
    readonly deps: HandlerDeps;
    readonly config: Configured;
    readonly started: number;
    readonly supabase: Parameters<typeof resumeExtraction>[2];
  },
): Promise<Result> {
  const { deps, started, supabase } = context;
  const resumed = await resumeExtraction(userId, cursor.token, supabase);
  if (resumed.kind !== "resumed") {
    return {
      outcome: resumed.kind === "refused" ? "cursor_expired" : "not_configured",
      userId,
      attempts: [],
    };
  }
  if (!await photoReadsOn(userId, supabase)) {
    const recorded = await recordResumed(resumed.usageId, {
      continuations: 0,
      cardsReturned: 0,
      truncated: true,
      stopped: true,
      cursor: null,
      tokens: tokensOf([]),
    }, supabase);
    return {
      outcome: "ok",
      userId,
      plan: resumed.plan,
      attempts: [],
      cards: [],
      setId: await openCardSet(resumed.usageId, supabase),
      partial: true,
      stopped: true,
      recorded,
    };
  }
  const apiKey = await deps.keys.get(resumed.provider);
  if (apiKey === null) {
    return { outcome: "unavailable", userId, plan: resumed.plan, attempts: [] };
  }
  const extract = caller(request, resumed, apiKey, deps);
  const on = await readOn(extract, {
    read: resumed.cardsRead,
    fronts: cursor.fronts,
    calls: MAX_CONTINUATIONS - resumed.continuations,
  }, () => mayStart(deps, started));
  const token = !on.done && !on.failed &&
      resumed.cardsRead + on.cards.length < MAX_PHOTO_CARDS &&
      resumed.continuations + on.calls < MAX_CONTINUATIONS
    ? deps.newToken()
    : null;
  const recorded = await recordResumed(resumed.usageId, {
    continuations: on.calls,
    cardsReturned: on.cards.length,
    truncated: !on.done,
    stopped: false,
    cursor: token,
    tokens: tokensOf(on.attempts),
  }, supabase);
  const served = {
    userId,
    plan: resumed.plan,
    provider: resumed.provider,
    promptVersion: resumed.prompt.versionId,
    attempts: on.attempts,
    recorded,
    dropped: on.dropped.length,
  };
  if (on.failed) return { outcome: "model_error", ...served };
  return {
    outcome: "ok",
    ...served,
    cards: on.cards,
    setId: await openCardSet(resumed.usageId, supabase),
    partial: !on.done,
    ...offered(token, recorded, [
      ...cursor.fronts,
      ...on.cards.map((card) => card.front),
    ]),
  };
}

/**
 * A request that reads the photo of [setId]'s cards again (ADR 0315), by one call to the reread
 * model whose cards take the place of the set's; the photo is not counted again.
 */
async function reread(
  request: ExtractRequest,
  setId: string,
  mark: Uint8Array,
  userId: UserId,
  context: {
    readonly deps: HandlerDeps;
    readonly supabase: Parameters<typeof beginReread>[3];
  },
): Promise<Result> {
  const { deps, supabase } = context;
  const start = await beginReread(userId, setId, mark, supabase);
  if (start.kind === "not_configured") {
    return { outcome: "not_configured", userId, attempts: [] };
  }
  if (start.kind === "reread_limit") {
    return {
      outcome: "reread_limit",
      userId,
      plan: start.plan,
      rereadLimit: { limit: start.rereadLimit, period: start.period },
      attempts: [],
    };
  }
  if (start.kind !== "started") {
    return { outcome: start.kind, userId, plan: start.plan, attempts: [] };
  }
  const apiKey = await deps.keys.get(start.provider);
  const called = deps.now();
  const read: Extraction = apiKey === null
    ? { kind: "model_error", attempts: [] }
    : await extractCards(
      request.image,
      request.languages,
      start.model,
      start.prompt.text,
      {
        provider: start.provider,
        apiKey,
        fetch: deps.fetch,
        now: deps.now,
        timeoutMs: deps.modelTimeoutMs,
      },
      {
        form: {
          ...(request.unread ? CARD_LIST_AND_UNREAD : CARD_LIST),
          maxTokens: REREAD_MAX_OUTPUT_TOKENS,
        },
      },
    );
  const usage = read.attempts[0]?.usage ?? null;
  const left = await finishReread(start.rereadId, {
    outcome: read.kind === "cards" ? "ok" : read.kind,
    cardsReturned: read.kind === "cards" ? read.cards.length : 0,
    inputTokens: usage?.promptTokens ?? null,
    outputTokens: usage?.completionTokens ?? null,
    latencyMs: deps.now() - called,
  }, supabase);
  const served = {
    userId,
    plan: start.plan,
    provider: start.provider,
    promptVersion: start.prompt.versionId,
    attempts: read.attempts,
    recorded: left !== "unrecorded",
  };
  switch (read.kind) {
    case "cards":
      return {
        outcome: "ok",
        ...served,
        cards: read.cards,
        setId,
        unread: read.unread,
        partial: read.cut,
        dropped: read.dropped.length,
        ...(left === "unrecorded" ? {} : { rereadsLeft: left }),
      };
    case "no_cards":
      return {
        outcome: "no_cards",
        ...served,
        unread: read.unread,
        dropped: 0,
      };
    case "invalid_output":
      return {
        outcome: "model_error",
        ...served,
        dropped: read.dropped.length,
      };
    case "model_error":
      return {
        outcome: apiKey === null ? "unavailable" : "model_error",
        ...served,
      };
  }
}

type Configured = Extract<Config, { kind: "configured" }>;

/** The cursor an answer offers: none without a token, or when the record did not keep it. */
function offered(
  token: CursorToken | null,
  recorded: boolean,
  fronts: readonly string[],
): { readonly cursor?: Cursor } {
  return token === null || !recorded
    ? {}
    : { cursor: { token, fronts: lastFronts(fronts) } };
}

/**
 * One model call reading [request]'s photo with [serving]'s provider, model and prompt, asking
 * after it for [followUp] when given. A first read also asks for the places not read, when
 * [request] does.
 */
function caller(
  request: ExtractRequest,
  serving: {
    readonly provider: Provider;
    readonly model: ModelId;
    readonly prompt: { readonly text: string };
  },
  apiKey: string,
  deps: HandlerDeps,
): (followUp?: string) => Promise<Extraction> {
  return (followUp) =>
    extractCards(
      request.image,
      request.languages,
      serving.model,
      serving.prompt.text,
      {
        provider: serving.provider,
        apiKey,
        fetch: deps.fetch,
        now: deps.now,
        timeoutMs: deps.modelTimeoutMs,
      },
      followUp !== undefined
        ? { followUp }
        : request.unread
        ? { form: CARD_LIST_AND_UNREAD }
        : {},
    );
}

/** A settings request (`settings.ts`), answered with its outcome's code and logged in one line. */
async function settings(
  request: Request,
  route: "key" | "configuration",
  deps: HandlerDeps,
): Promise<Response> {
  if (request.method !== "POST") {
    return Response.json({ error: "method_not_allowed" }, { status: 405 });
  }
  const config = deps.config;
  if (config.kind === "not_configured") {
    return Response.json({ error: "not_configured" }, { status: 503 });
  }
  const context = {
    supabase: {
      url: config.supabaseUrl,
      serviceRoleKey: config.serviceRoleKey,
      fetch: deps.fetch,
    },
    keys: deps.keys,
    fetch: deps.fetch,
    now: deps.now,
    modelTimeoutMs: deps.modelTimeoutMs,
  };
  let outcome: SettingsOutcome;
  try {
    outcome = route === "key"
      ? await saveKey(request, context)
      : await saveDraft(request, context);
  } catch (error) {
    deps.log({ settings: route, outcome: "internal" });
    throw error;
  }
  deps.log({ settings: route, outcome: outcome.kind });
  const body = outcome.kind === "saved"
    ? {
      saved: true,
      ...(outcome.configurationId === undefined
        ? {}
        : { configuration_id: outcome.configurationId }),
    }
    : { error: outcome.kind };
  return Response.json(body, { status: settingsStatus(outcome) });
}

/** What [attempts] used together. */
function tokensOf(attempts: readonly Attempt[]): Tokens {
  const sum = (pick: (usage: Usage) => number) =>
    attempts.reduce(
      (total, { usage }) => total + (usage === null ? 0 : pick(usage)),
      0,
    );
  return {
    input: sum((usage) => usage.promptTokens),
    output: sum((usage) => usage.completionTokens),
    cacheRead: sum((usage) => usage.cachedTokens),
  };
}

/** Whether a model call may still start, early enough to end inside the Edge Function's limit. */
function mayStart(deps: HandlerDeps, started: number): boolean {
  return deps.now() - started < RETRY_START_LIMIT_MS;
}

/** How a model call failed, or null when it answered cards or a valid empty list. */
function failureOf(extraction: Extraction): AttemptFailure | null {
  switch (extraction.kind) {
    case "cards":
    case "no_cards":
      return null;
    case "invalid_output":
      return "invalid_output";
    case "model_error":
      return extraction.attempts.some((attempt) => attempt.timedOut)
        ? "timeout"
        : "model_error";
  }
}

function log(
  deps: HandlerDeps,
  started: number,
  result: Result,
  givenBack: boolean | null = null,
): void {
  const usages = result.attempts.flatMap((attempt) =>
    attempt.usage === null ? [] : [attempt.usage]
  );
  const sum = (pick: (usage: (typeof usages)[number]) => number) =>
    usages.length === 0
      ? null
      : usages.reduce((total, usage) => total + pick(usage), 0);
  deps.log({
    user_id: result.userId,
    plan: result.plan ?? null,
    provider: result.provider ?? null,
    model: result.attempts.at(-1)?.model ?? null,
    prompt_version: result.promptVersion ?? null,
    latency_ms: Math.round(deps.now() - started),
    prompt_tokens: sum((usage) => usage.promptTokens),
    completion_tokens: sum((usage) => usage.completionTokens),
    dropped_cards: result.dropped ?? null,
    outcome_recorded: result.recorded ?? null,
    given_back: givenBack,
    reread: result.reread ?? false,
    ...(result.attempts.some((attempt) => attempt.noProvider)
      ? { provider_error: NO_PROVIDER }
      : {}),
    outcome: result.outcome,
  });
}
