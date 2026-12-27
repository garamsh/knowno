/**
 * `POST` by an admin answers how OpenRouter and the stored key stand now: the remaining limit and
 * the usage, never the key, its name or any part of it. The answer is kept for a minute, so opening
 * the page again asks the provider nothing.
 */

import { authenticate, SupabaseError } from "../_shared/auth.ts";
import { vaultKeys } from "../_shared/keys.ts";
import type { Config } from "./config.ts";

export const OPENROUTER_KEY_URL = "https://openrouter.ai/api/v1/key";
export const KEPT_MS = 60_000;
const PROVIDER_TIMEOUT_MS = 5_000;

export type OpenRouterStatus =
  | {
    readonly state: "ok";
    readonly latency_ms: number;
    /** What the key may still spend, null for a key without a limit. */
    readonly remaining_usd: number | null;
    readonly usage_usd: number;
    /** The usage of this UTC calendar month. */
    readonly month_usage_usd: number;
  }
  /** No key is stored. */
  | { readonly state: "no_key" }
  /** OpenRouter answered with [status] and no key's figures. */
  | { readonly state: "refused"; readonly status: number }
  /** No answer within the time limit. */
  | { readonly state: "unreachable" }
  /** An answer without the figures. */
  | { readonly state: "unreadable" };

export type Report = {
  readonly checked_at: string;
  readonly openrouter: OpenRouterStatus;
};

export type HandlerDeps = {
  readonly config: Config;
  readonly fetch: typeof fetch;
  /** Milliseconds since the epoch. */
  readonly now: () => number;
  /** The one line logged per request: never a token, a key or what the provider sent. */
  readonly log: (entry: { outcome: string; status: number }) => void;
};

export function createHandler(
  deps: HandlerDeps,
): (request: Request) => Promise<Response> {
  const config = deps.config;
  const keys = config.kind === "configured"
    ? vaultKeys({
      url: config.supabaseUrl,
      serviceRoleKey: config.serviceRoleKey,
      fetch: deps.fetch,
      now: deps.now,
    })
    : null;
  // Kept as a promise, so requests arriving together ask once.
  let kept: { report: Promise<Report>; at: number } | null = null;

  const ask = async (): Promise<Report> => {
    const key = await keys!.get("openrouter");
    const openrouter: OpenRouterStatus = key === null
      ? { state: "no_key" }
      : await openRouterStatus(key, deps);
    return { checked_at: new Date(deps.now()).toISOString(), openrouter };
  };

  return async (request) => {
    const reply = (status: number, outcome: string, body: unknown) => {
      deps.log({ outcome, status });
      return Response.json(body, { status });
    };
    const refuse = (status: number, outcome: string) =>
      reply(status, outcome, { error: outcome });
    if (request.method !== "POST") return refuse(405, "method_not_allowed");
    if (config.kind === "not_configured") return refuse(503, "not_configured");
    try {
      const authorization = request.headers.get("Authorization");
      const userId = await authenticate(authorization, {
        url: config.supabaseUrl,
        serviceRoleKey: config.serviceRoleKey,
        fetch: deps.fetch,
      });
      if (userId === null) return refuse(401, "unauthenticated");
      if (!await isAdmin(authorization!, config, deps)) {
        return refuse(403, "forbidden");
      }
      if (kept === null || deps.now() - kept.at >= KEPT_MS) {
        const report = ask();
        kept = { report, at: deps.now() };
        report.catch(() => kept = null);
      }
      const report = await kept.report;
      return reply(200, report.openrouter.state, report);
    } catch (error) {
      if (!(error instanceof SupabaseError)) throw error;
      return refuse(502, "unavailable");
    }
  };
}

/** `is_admin()` as the caller, so the database decides from their own token. */
async function isAdmin(
  authorization: string,
  config: { supabaseUrl: string; anonKey: string },
  deps: HandlerDeps,
): Promise<boolean> {
  const response = await deps.fetch(
    `${config.supabaseUrl}/rest/v1/rpc/is_admin`,
    {
      method: "POST",
      headers: {
        apikey: config.anonKey,
        Authorization: authorization,
        "Content-Type": "application/json",
      },
      body: "{}",
    },
  ).catch((cause: unknown) => {
    throw new SupabaseError("the database could not be reached", { cause });
  });
  if (!response.ok) {
    await response.body?.cancel();
    throw new SupabaseError(`is_admin answered ${response.status}`);
  }
  return await response.json() === true;
}

async function openRouterStatus(
  key: string,
  deps: HandlerDeps,
): Promise<OpenRouterStatus> {
  const started = deps.now();
  let response: Response;
  let body: unknown;
  try {
    response = await deps.fetch(OPENROUTER_KEY_URL, {
      headers: { Authorization: `Bearer ${key}` },
      signal: AbortSignal.timeout(PROVIDER_TIMEOUT_MS),
    });
    if (!response.ok) {
      await response.body?.cancel();
      return { state: "refused", status: response.status };
    }
    body = await response.json();
  } catch (error) {
    return {
      state: error instanceof SyntaxError ? "unreadable" : "unreachable",
    };
  }
  // Only these figures leave: the answer also names the key.
  const data = (body as { data?: Record<string, unknown> } | null)?.data;
  const usage = data?.usage;
  const month = data?.usage_monthly;
  const remaining = data?.limit_remaining ?? null;
  if (
    typeof usage !== "number" || typeof month !== "number" ||
    (remaining !== null && typeof remaining !== "number")
  ) {
    return { state: "unreadable" };
  }
  return {
    state: "ok",
    latency_ms: deps.now() - started,
    remaining_usd: remaining,
    usage_usd: usage,
    month_usage_usd: month,
  };
}
