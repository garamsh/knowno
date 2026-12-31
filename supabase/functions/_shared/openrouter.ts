/**
 * What the functions send OpenRouter (ADR 0356): its addresses, the terms every model request
 * states for itself, and its refusal when no provider of the model meets them.
 */

export const OPENROUTER_CHAT_URL =
  "https://openrouter.ai/api/v1/chat/completions";
export const OPENROUTER_RESPONSES_URL =
  "https://openrouter.ai/api/v1/responses";
export const OPENROUTER_KEY_URL = "https://openrouter.ai/api/v1/key";

/**
 * No provider that stores the request or may train on it: OpenRouter's "Provider Selection",
 * `zdr` and `data_collection`, read 2026-12-28.
 */
const TERMS = { zdr: true, data_collection: "deny" } as const;

/** [body] with the terms in its `provider`, beside the routing preferences it already holds. */
export function openRouterBody(
  body: Readonly<Record<string, unknown>> & {
    readonly provider?: Readonly<Record<string, unknown>>;
  },
): Record<string, unknown> {
  return { ...body, provider: { ...body.provider, ...TERMS } };
}

/** The code a log line and a settings answer name the refusal by. */
export const NO_PROVIDER = "no_provider_for_terms";

/**
 * Whether [status] and [body] are OpenRouter refusing a request because no provider of its model
 * meets the request's conditions: a 404 whose message names the data policy, or the 503 of unmet
 * routing requirements. A model that does not exist answers 404 with neither.
 */
export function noProviderForTerms(
  status: number | null,
  body: unknown,
): boolean {
  if (status !== 404 && status !== 503) return false;
  const error = isRecord(body) ? body.error : undefined;
  const message = isRecord(error) ? error.message : undefined;
  return typeof message === "string" &&
    /data policy|routing requirements/i.test(message);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
