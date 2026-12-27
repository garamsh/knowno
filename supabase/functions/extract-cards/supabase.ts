/** The caller's plan, prompt and photo count, through `public.begin_extraction`, and its outcome. */

import {
  type SupabaseDeps,
  SupabaseError,
  type UserId,
} from "../_shared/auth.ts";
import type { CursorToken } from "./continuation.ts";
import { type ModelId, modelId } from "./model.ts";
import { parseProvider, type Provider } from "./providers.ts";

/** The plans, as `private.plan_versions` names them; `special` has no photo limit (ADR 0177). */
export const PLANS = ["free", "pro", "max", "special"] as const;
export type Plan = (typeof PLANS)[number];

export function parsePlan(value: unknown): Plan | null {
  return PLANS.find((known) => known === value) ?? null;
}

/** The period a plan's photo limit counts over: a calendar month or a day in Asia/Seoul. */
export type Period = "month" | "day";

/** A saved prompt version: its id in `private.prompt_versions` and the instructions it holds. */
export type Prompt = { readonly versionId: number; readonly text: string };

/**
 * What one photo of the user may do: be extracted by the provider, model and prompt of the
 * configuration serving it, recorded against the photo limit of the plan's version for its period;
 * be refused at that limit; be refused uncounted because that provider has no key (ADR 0162); or
 * nothing, when the plan has no version or configuration, the configuration has no prompt, or it
 * names no model the function would call.
 */
export type Start =
  | {
    readonly kind: "allowed";
    /** The `extraction_usage` row recorded for the photo, which names its call record. */
    readonly usageId: number;
    readonly plan: Plan;
    readonly provider: Provider;
    readonly model: ModelId;
    readonly prompt: Prompt;
  }
  | { readonly kind: "unavailable"; readonly plan: Plan }
  | {
    readonly kind: "rate_limited";
    readonly plan: Plan;
    readonly photoLimit: number;
    readonly period: Period;
  }
  | { readonly kind: "not_configured" };

/** Whether an admin suspended the user (`public.user_suspended`); a suspended user extracts nothing. */
export async function userSuspended(
  userId: UserId,
  deps: SupabaseDeps,
): Promise<boolean> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/user_suspended`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${deps.serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ user_id: userId }),
    },
  );
  if (!response.ok) {
    throw new SupabaseError(`user_suspended answered ${response.status}`);
  }
  const suspended: unknown = await response.json();
  if (typeof suspended !== "boolean") {
    throw new SupabaseError("user_suspended answered no boolean");
  }
  return suspended;
}

/**
 * Resolves the user's plan and the configuration serving the photo, its provider, model and prompt
 * (ADR 0162, ADR 0182: an admin is served the plan's draft while one is set, or the
 * [configurationId] a trial names) and, when its provider has a key in Vault and under
 * the photo limit of the plan's version, records the photo with what serves it.
 */
export async function beginExtraction(
  userId: UserId,
  configurationId: number | null,
  deps: SupabaseDeps,
): Promise<Start> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/begin_extraction`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${deps.serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        user_id: userId,
        configuration_id: configurationId,
      }),
    },
  );
  if (!response.ok) {
    throw new SupabaseError(`begin_extraction answered ${response.status}`);
  }
  const rows: unknown = await response.json();
  if (!Array.isArray(rows)) {
    throw new SupabaseError("begin_extraction answered no rows");
  }
  if (rows.length === 0) return { kind: "not_configured" };
  const row: unknown = rows[0];
  if (typeof row !== "object" || row === null) {
    throw new SupabaseError("begin_extraction answered a row that is not one");
  }
  const {
    plan: planName,
    provider: providerName,
    model,
    available,
    photo_limit: limit,
    period,
    allowed,
    prompt_version_id: versionId,
    prompt,
    usage_id: usageId,
  } = row as Record<string, unknown>;
  const plan = parsePlan(planName);
  const provider = parseProvider(providerName);
  // Null for a plan with no limit, whose photos are never refused.
  const photoLimit = typeof limit === "number" ? limit : null;
  if (
    plan === null ||
    (period !== "month" && period !== "day") || provider === null ||
    typeof available !== "boolean" ||
    typeof allowed !== "boolean" || (limit !== null && photoLimit === null) ||
    typeof versionId !== "number" || !Number.isSafeInteger(versionId) ||
    typeof prompt !== "string"
  ) {
    throw new SupabaseError("begin_extraction answered a row it should not");
  }
  if (!available) return { kind: "unavailable", plan };
  if (!allowed) {
    if (photoLimit === null) {
      throw new SupabaseError(
        "begin_extraction refused a photo under no limit",
      );
    }
    return { kind: "rate_limited", plan, photoLimit, period };
  }
  if (typeof usageId !== "number" || !Number.isSafeInteger(usageId)) {
    throw new SupabaseError(
      "begin_extraction allowed a photo it did not record",
    );
  }
  const id = typeof model === "string" ? modelId(provider, model) : null;
  return id === null ? { kind: "not_configured" } : {
    kind: "allowed",
    usageId,
    plan,
    provider,
    model: id,
    prompt: { versionId, text: prompt },
  };
}

/** What a request's model calls used, as the provider counted them; a call that reported none is 0. */
export type Tokens = {
  readonly input: number;
  readonly output: number;
  readonly cacheRead: number;
};

/** How a counted photo's model calls failed, each attempt's kind in `Finish.failures`. */
export type AttemptFailure = "invalid_output" | "model_error" | "timeout";

/**
 * How a counted photo's extraction ended (ADR 0130): its outcome, its first read's model calls and
 * the failure of each that failed, the request's milliseconds until then, the cards answered and
 * the replies' cards dropped, and whether the page was left unread past the cards answered (ADR
 * 0135, ADR 0138). `continuations` counts the calls that read on after a cut reply, and `cursor` is
 * the token a later request goes on with, null when the page is done.
 */
export type Finish = {
  readonly outcome: "ok" | "no_cards" | "invalid_output" | "model_error";
  readonly attempts: 1 | 2;
  readonly latencyMs: number;
  readonly cardsReturned: number;
  readonly cardsDropped: number;
  readonly failures: readonly AttemptFailure[];
  readonly truncated: boolean;
  /** Whether the page goes on and was read no further for the month's cost (ADR 0316). */
  readonly stopped: boolean;
  readonly continuations: number;
  readonly cursor: CursorToken | null;
  readonly tokens: Tokens;
};

/**
 * Records [finish] on the call record of [usageId], through `public.finish_extraction`, answering
 * whether it was recorded. The record is telemetry: its failure never decides the photo's answer.
 */
export async function finishExtraction(
  usageId: number,
  finish: Finish,
  deps: SupabaseDeps,
): Promise<boolean> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/finish_extraction`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${deps.serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        usage_id: usageId,
        outcome: finish.outcome,
        attempts: finish.attempts,
        latency_ms: Math.round(finish.latencyMs),
        cards_returned: finish.cardsReturned,
        cards_dropped: finish.cardsDropped,
        failures: finish.failures,
        truncated: finish.truncated,
        continuations: finish.continuations,
        cursor: finish.cursor,
        input_tokens: finish.tokens.input,
        output_tokens: finish.tokens.output,
        cache_read_tokens: finish.tokens.cacheRead,
        stopped: finish.stopped,
      }),
    },
  ).catch(() => null);
  return response?.ok ?? false;
}

/**
 * A photo a cursor goes on with (ADR 0138): its usage row, the plan, model and prompt version that
 * served its first read, and the cards and continuing calls it has had; or `refused`, when the
 * cursor is unknown, used, expired or another user's.
 */
export type Resume =
  | {
    readonly kind: "resumed";
    readonly usageId: number;
    readonly plan: Plan;
    readonly provider: Provider;
    readonly model: ModelId;
    readonly prompt: Prompt;
    readonly cardsRead: number;
    readonly continuations: number;
  }
  | { readonly kind: "refused" }
  | { readonly kind: "not_configured" };

/** Takes [token] for [userId] through `public.resume_extraction`, so it cannot be taken again. */
export async function resumeExtraction(
  userId: UserId,
  token: CursorToken,
  deps: SupabaseDeps,
): Promise<Resume> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/resume_extraction`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${deps.serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ user_id: userId, cursor: token }),
    },
  );
  if (!response.ok) {
    throw new SupabaseError(`resume_extraction answered ${response.status}`);
  }
  const rows: unknown = await response.json();
  if (!Array.isArray(rows)) {
    throw new SupabaseError("resume_extraction answered no rows");
  }
  if (rows.length === 0) return { kind: "refused" };
  const row: unknown = rows[0];
  if (typeof row !== "object" || row === null) {
    throw new SupabaseError("resume_extraction answered a row that is not one");
  }
  const {
    usage_id: usageId,
    plan: planName,
    provider: providerName,
    model,
    prompt_version_id: versionId,
    prompt,
    cards_read: cardsRead,
    continuations,
  } = row as Record<string, unknown>;
  const plan = parsePlan(planName);
  const provider = parseProvider(providerName);
  if (
    plan === null ||
    provider === null ||
    !isCount(usageId) || !isCount(versionId) || typeof prompt !== "string" ||
    !isCount(cardsRead) || !isCount(continuations)
  ) {
    throw new SupabaseError("resume_extraction answered a row it should not");
  }
  const id = typeof model === "string" ? modelId(provider, model) : null;
  return id === null ? { kind: "not_configured" } : {
    kind: "resumed",
    usageId,
    plan,
    provider,
    model: id,
    prompt: { versionId, text: prompt },
    cardsRead,
    continuations,
  };
}

/**
 * How a request that went on with a cursor read: its continuing calls, the cards it answered,
 * whether the page is still unread past them, and the next cursor, null when the page is done.
 */
export type Resumed = {
  readonly continuations: number;
  readonly cardsReturned: number;
  readonly truncated: boolean;
  /** Whether the page goes on and was read no further for the month's cost (ADR 0316). */
  readonly stopped: boolean;
  readonly cursor: CursorToken | null;
  readonly tokens: Tokens;
};

/**
 * Adds [resumed] to the call record of [usageId], through `public.record_resumed_extraction`,
 * answering whether it was recorded. Like `finishExtraction`, it never decides the answer.
 */
export async function recordResumed(
  usageId: number,
  resumed: Resumed,
  deps: SupabaseDeps,
): Promise<boolean> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/record_resumed_extraction`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${deps.serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        usage_id: usageId,
        continuations: resumed.continuations,
        cards_returned: resumed.cardsReturned,
        truncated: resumed.truncated,
        cursor: resumed.cursor,
        input_tokens: resumed.tokens.input,
        output_tokens: resumed.tokens.output,
        cache_read_tokens: resumed.tokens.cacheRead,
        stopped: resumed.stopped,
      }),
    },
  ).catch(() => null);
  return response?.ok ?? false;
}

/**
 * Whether the bearer of [token] is an admin who signed in within the last 10 minutes, through
 * `public.admin_ai_session` called as that user: `recent`, `stale`, or `not_admin`.
 */
export async function adminSession(
  token: string,
  deps: SupabaseDeps,
): Promise<"recent" | "stale" | "not_admin"> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/admin_ai_session`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: "{}",
    },
  );
  if (response.status === 401 || response.status === 403) {
    await response.body?.cancel();
    return "not_admin";
  }
  if (!response.ok) {
    throw new SupabaseError(`admin_ai_session answered ${response.status}`);
  }
  const recent: unknown = await response.json();
  if (typeof recent !== "boolean") {
    throw new SupabaseError("admin_ai_session answered no boolean");
  }
  return recent ? "recent" : "stale";
}

/** Calls the `service_role` function [name] with [args], answering its JSON result. */
async function serviceCall(
  name: string,
  args: Record<string, unknown>,
  deps: SupabaseDeps,
): Promise<unknown> {
  const response = await deps.fetch(`${deps.url}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: {
      apikey: deps.serviceRoleKey,
      Authorization: `Bearer ${deps.serviceRoleKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(args),
  });
  if (!response.ok) {
    await response.body?.cancel();
    // The status alone: the arguments may hold a key.
    throw new SupabaseError(`${name} answered ${response.status}`);
  }
  return await response.json();
}

/**
 * Stores [key] in Vault as [provider]'s for [adminId], through `public.save_provider_key`, after
 * its check call parsed: whether it was saved, or refused as malformed.
 */
export async function saveProviderKey(
  adminId: UserId,
  provider: Provider,
  key: string,
  deps: SupabaseDeps,
): Promise<boolean> {
  const answer = await serviceCall("save_provider_key", {
    admin_id: adminId,
    provider,
    key,
  }, deps);
  if (answer !== "saved" && answer !== "bad_key") {
    throw new SupabaseError("save_provider_key answered an unknown result");
  }
  return answer === "saved";
}

/**
 * Saves [provider], [model] and [promptVersionId] as [plan]'s one draft for [adminId], through
 * `public.save_ai_configuration`, after its check call parsed, answering the configuration's id
 * (ADR 0182). Without a prompt version the draft keeps the plan's draft's, or else its active
 * one's. Null when the database holds no such version.
 */
export async function saveConfiguration(
  adminId: UserId,
  plan: Plan,
  provider: Provider,
  model: ModelId,
  promptVersionId: number | undefined,
  deps: SupabaseDeps,
): Promise<number | null> {
  const id = await serviceCall("save_ai_configuration", {
    admin_id: adminId,
    plan,
    provider,
    model,
    ...(promptVersionId === undefined
      ? {}
      : { prompt_version_id: promptVersionId }),
  }, deps);
  if (id === null) return null;
  if (!isCount(id)) {
    throw new SupabaseError("save_ai_configuration answered no id");
  }
  return id;
}

function isCount(value: unknown): value is number {
  return typeof value === "number" && Number.isSafeInteger(value) && value >= 0;
}

/**
 * Whether the user's photos are read on past their first read (ADR 0316): not once the month's cost
 * of them has reached the plan's. An answer that is none reads on, so a fault cuts no page short.
 */
export async function photoReadsOn(
  userId: UserId,
  deps: SupabaseDeps,
): Promise<boolean> {
  const answer = await serviceCall("photo_read_on", { user_id: userId }, deps)
    .catch(() => null);
  return answer !== false;
}

/** Gives back a counted photo (ADR 0268); false when the record did not keep it. */
export async function giveBackExtraction(
  usageId: number,
  deps: SupabaseDeps,
): Promise<boolean> {
  const response = await deps.fetch(
    `${deps.url}/rest/v1/rpc/give_back_extraction`,
    {
      method: "POST",
      headers: {
        apikey: deps.serviceRoleKey,
        Authorization: `Bearer ${deps.serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ usage_id: usageId }),
    },
  ).catch(() => null);
  return response?.ok ?? false;
}

/**
 * The id of the set of cards the photo of [usageId] made (ADR 0310), which a refinement of them
 * names; null when it could not be given, which never decides the photo's answer.
 */
export async function openCardSet(
  usageId: number,
  deps: SupabaseDeps,
): Promise<string | null> {
  const response = await deps.fetch(`${deps.url}/rest/v1/rpc/open_card_set`, {
    method: "POST",
    headers: {
      apikey: deps.serviceRoleKey,
      Authorization: `Bearer ${deps.serviceRoleKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ usage_id: usageId }),
  }).catch(() => null);
  if (response === null || !response.ok) {
    await response?.body?.cancel();
    return null;
  }
  const id: unknown = await response.json().catch(() => null);
  return typeof id === "string" ? id : null;
}

/**
 * Keeps [mark] as the photo's of [usageId] through `public.mark_photo` (ADR 0315), which keeps
 * none for a plan not open, answering whether the call succeeded. A photo without one cannot be read
 * again, which never decides the photo's answer.
 */
export async function markPhoto(
  usageId: number,
  mark: Uint8Array,
  deps: SupabaseDeps,
): Promise<boolean> {
  const response = await deps.fetch(`${deps.url}/rest/v1/rpc/mark_photo`, {
    method: "POST",
    headers: {
      apikey: deps.serviceRoleKey,
      Authorization: `Bearer ${deps.serviceRoleKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ usage_id: usageId, mark: bytea(mark) }),
  }).catch(() => null);
  await response?.body?.cancel();
  return response?.ok ?? false;
}

/** [bytes] as Postgres reads a `bytea`. */
function bytea(bytes: Uint8Array): string {
  return `\\x${
    Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("")
  }`;
}

const REREAD_REFUSALS = [
  "not_open",
  "set_not_found",
  "reread_done",
  "reread_expired",
  "other_photo",
  "month_limit",
  "unavailable",
  "busy",
] as const;

/**
 * Whether a photo may be read again: by the model, provider and prompt that then serve it, recorded
 * as [rereadId]; refused at a limit of its period; refused for the reason named; or nothing, when
 * the plan has no terms or no prompt, or the model is none the function would call.
 */
export type RereadStart =
  | {
    readonly kind: "started";
    readonly rereadId: number;
    readonly plan: Plan;
    readonly provider: Provider;
    readonly model: ModelId;
    readonly prompt: Prompt;
  }
  | {
    readonly kind: "reread_limit";
    readonly plan: Plan;
    readonly rereadLimit: number;
    readonly period: Period;
  }
  | {
    readonly kind: (typeof REREAD_REFUSALS)[number];
    readonly plan: Plan;
  }
  | { readonly kind: "not_configured" };

/**
 * Begins reading the photo of [setId] again through `public.begin_reread` (ADR 0315), [mark] being
 * that of the photo sent.
 */
export async function beginReread(
  userId: UserId,
  setId: string,
  mark: Uint8Array,
  deps: SupabaseDeps,
): Promise<RereadStart> {
  const rows = await serviceCall("begin_reread", {
    user_id: userId,
    set_id: setId,
    mark: bytea(mark),
  }, deps);
  if (!Array.isArray(rows)) {
    throw new SupabaseError("begin_reread answered no rows");
  }
  if (rows.length === 0) return { kind: "not_configured" };
  const row: unknown = rows[0];
  if (typeof row !== "object" || row === null) {
    throw new SupabaseError("begin_reread answered a row that is not one");
  }
  const {
    verdict,
    plan: planName,
    reread_limit: rereadLimit,
    period,
    reread_id: rereadId,
    provider: providerName,
    model,
    prompt_version_id: versionId,
    prompt,
  } = row as Record<string, unknown>;
  const plan = parsePlan(planName);
  if (plan === null) {
    throw new SupabaseError("begin_reread answered an unknown plan");
  }
  const refusal = REREAD_REFUSALS.find((known) => known === verdict);
  if (refusal !== undefined) return { kind: refusal, plan };
  if (
    verdict === "reread_limit" && isCount(rereadLimit) &&
    (period === "month" || period === "day")
  ) {
    return { kind: verdict, plan, rereadLimit, period };
  }
  const provider = parseProvider(providerName);
  if (
    verdict !== "started" || provider === null || !isCount(rereadId) ||
    !isCount(versionId) || typeof prompt !== "string"
  ) {
    throw new SupabaseError("begin_reread answered a row it should not");
  }
  const id = typeof model === "string" ? modelId(provider, model) : null;
  return id === null ? { kind: "not_configured" } : {
    kind: "started",
    rereadId,
    plan,
    provider,
    model: id,
    prompt: { versionId, text: prompt },
  };
}

/** How a photo read again ended: its outcome, the cards answered, and the call's tokens and time. */
export type RereadFinish = {
  readonly outcome: Finish["outcome"];
  readonly cardsReturned: number;
  readonly inputTokens: number | null;
  readonly outputTokens: number | null;
  readonly latencyMs: number;
};

/**
 * Records [finish] on the read [rereadId] through `public.finish_reread`, answering how many more
 * the user may have this month, null for no limit; or `unrecorded`, which never decides the answer.
 */
export async function finishReread(
  rereadId: number,
  finish: RereadFinish,
  deps: SupabaseDeps,
): Promise<number | null | "unrecorded"> {
  const left = await serviceCall("finish_reread", {
    reread_id: rereadId,
    outcome: finish.outcome,
    cards_returned: finish.cardsReturned,
    input_tokens: finish.inputTokens,
    output_tokens: finish.outputTokens,
    latency_ms: Math.round(finish.latencyMs),
  }, deps).catch(() => "unrecorded");
  return left === null || isCount(left) ? left : "unrecorded";
}
