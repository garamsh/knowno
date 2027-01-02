/**
 * `POST /assistant/refine`: the client's cards changed as one request asks, and answered whole
 * (ADR 0310). Nothing is stored but the message's record, which holds no text.
 */

import { SupabaseError } from "../_shared/auth.ts";
import type { Provider } from "../_shared/keys.ts";
import { type Image, readImage } from "../_shared/pixels.ts";
import {
  type Answer,
  type Caller,
  failureFields,
  isRecord,
  MAX_BODY_BYTES,
  readBody,
  refusal,
  refuseSuspended,
  UUID,
} from "./answer.ts";
import { plus, ZERO } from "./converse.ts";
import {
  ADAPTERS,
  type CallResult,
  type CallUsage,
  fetchFailed,
  NO_USAGE,
  type ProviderFailure,
  refusalOf,
  sseEvents,
  StreamError,
  withInputAtLeast,
} from "./providers.ts";
import {
  batchesOf,
  cardText,
  readSources,
  Revision,
  type Source,
  viewOf,
} from "./refine_cards.ts";
import {
  type Ask,
  askUnsaid,
  REFINE_PROMPT,
  REFINE_TOOL,
  refineTool,
  refineTurn,
} from "./refine_prompt.ts";
import {
  beginRefinement,
  type Effort,
  EFFORTS,
  finishRefinement,
  type Outcome,
  type RefinementStart,
} from "./supabase.ts";
import { ASSISTANT_PHOTO_ESTIMATE_TOKENS } from "./worker.ts";

/** The most a request may hold: `more` sends every card of a set, to add none twice. */
export const LIMITS = {
  change: { cards: 100, text: 20_000 },
  more: { cards: 300, text: 30_000 },
} as const;
export const MAX_ASK = 300;
export const MAX_MATERIAL = 20_000;
/** Photo import's limit, since the photo is the one it read. */
export const MAX_PHOTO_BYTES = 6 * 1024 * 1024;
const MAX_REQUEST_BYTES = Math.ceil(MAX_PHOTO_BYTES / 3) * 4 + MAX_BODY_BYTES;
const MAX_SETS = 50;

/**
 * What one call is given, so that its answer stays well under `MAX_OUTPUT_TOKENS`: a card is
 * answered in about 130 tokens, its JSON included.
 */
export const BATCH = { cards: 25, text: 4_000 } as const;

/** How long a request may take: Cloudflare ends one unanswered for 100 s (ADR 0268). */
export const REFINE_LIMIT_MS = 90_000;
/** The least time a call is begun with. */
const MIN_CALL_MS = 10_000;

type Material =
  | { readonly kind: "text"; readonly text: string }
  /** The photo as a data address. */
  | { readonly kind: "photo"; readonly address: string };

type Refinement = {
  /** The sets the cards are of, null for the cards of a note. */
  readonly setIds: readonly string[] | null;
  readonly sources: readonly Source[];
  readonly ask: Ask;
  readonly material: Material | null;
};

type Read =
  | { readonly kind: "read"; readonly refinement: Refinement }
  | { readonly kind: "bad_request" }
  | { readonly kind: "unsupported_type" }
  | {
    readonly kind: "too_large";
    readonly what: "cards" | "card_text" | "ask" | "material";
    readonly max: number;
  };

const BASE64 = /^[A-Za-z0-9+/]*={0,2}$/;

/** The photo [base64] holds, its pixels alone (ADR 0298), or why it is refused. */
function readPhoto(
  base64: string,
): Image | "bad_request" | "too_large" | "unsupported_type" {
  if (base64.length % 4 !== 0 || !BASE64.test(base64)) return "bad_request";
  const padding = base64.endsWith("==") ? 2 : base64.endsWith("=") ? 1 : 0;
  if (base64.length / 4 * 3 - padding > MAX_PHOTO_BYTES) return "too_large";
  return readImage(base64) ?? "unsupported_type";
}

function readAsk(value: unknown): Ask | null {
  if (!isRecord(value)) return null;
  switch (value.kind) {
    case "easier":
    case "shorter":
    case "split":
    case "more":
      return { kind: value.kind };
    case "text": {
      const text = typeof value.text === "string" ? value.text.trim() : "";
      return text === "" ? null : { kind: "text", text };
    }
    default:
      return null;
  }
}

/** The set ids [value] names, null for none, or undefined when it is no list of them. */
function readSets(value: unknown): readonly string[] | null | undefined {
  if (value === undefined || value === null) return null;
  if (
    !Array.isArray(value) || value.length === 0 || value.length > MAX_SETS
  ) return undefined;
  const ids = value.flatMap((id) =>
    typeof id === "string" && UUID.test(id.toLowerCase())
      ? [id.toLowerCase()]
      : []
  );
  return ids.length === value.length ? ids : undefined;
}

/** The refinement [body] asks for. What is over a limit is refused, never cut. */
export function readRefinement(body: unknown): Read {
  const bad: Read = { kind: "bad_request" };
  if (!isRecord(body)) return bad;
  const ask = readAsk(body.ask);
  const setIds = readSets(body.set_ids);
  if (ask === null || setIds === undefined) return bad;
  const more = ask.kind === "more";
  // Only a new set is added to, from the material it was made of.
  if (more ? setIds === null : body.material !== undefined) return bad;
  if (ask.kind === "text" && ask.text.length > MAX_ASK) {
    return { kind: "too_large", what: "ask", max: MAX_ASK };
  }
  const limits = more ? LIMITS.more : LIMITS.change;
  if (Array.isArray(body.cards) && body.cards.length > limits.cards) {
    return { kind: "too_large", what: "cards", max: limits.cards };
  }
  const sources = readSources(body.cards);
  if (sources === null) return bad;
  const text = sources.reduce((sum, source) => sum + cardText(source), 0);
  if (text > limits.text) {
    return { kind: "too_large", what: "card_text", max: limits.text };
  }
  let material: Material | null = null;
  if (more) {
    const given = body.material;
    if (!isRecord(given)) return bad;
    if (given.kind === "text" && typeof given.text === "string") {
      if (given.text.trim() === "") return bad;
      if (given.text.length > MAX_MATERIAL) {
        return { kind: "too_large", what: "material", max: MAX_MATERIAL };
      }
      material = { kind: "text", text: given.text };
    } else if (given.kind === "photo" && typeof given.image === "string") {
      const photo = readPhoto(given.image);
      if (photo === "bad_request" || photo === "unsupported_type") {
        return { kind: photo };
      }
      if (photo === "too_large") {
        return { kind: "too_large", what: "material", max: MAX_PHOTO_BYTES };
      }
      material = {
        kind: "photo",
        address: `data:${photo.type};base64,${photo.base64}`,
      };
    } else return bad;
  }
  return { kind: "read", refinement: { setIds, sources, ask, material } };
}

/** How a call that gave no answer ended. */
type Failure = {
  readonly outcome: "model_error" | "time_limit" | "cut";
  readonly provider?: ProviderFailure;
};

/**
 * The effort a step above [model]'s. Anthropic's own API refuses an effort by a per-model table the
 * configuration was saved against, so a model there keeps the one it was saved with.
 */
function deeper(
  { provider, effort }: {
    readonly provider: Provider;
    readonly effort: Effort;
  },
): Effort {
  return provider === "anthropic"
    ? effort
    : EFFORTS[EFFORTS.indexOf(effort) + 1] ?? effort;
}

/** Waits for every one of [tasks], then throws the first error among them. */
async function allDone(tasks: readonly Promise<void>[]): Promise<void> {
  const failed = (await Promise.allSettled(tasks)).find((task) =>
    task.status === "rejected"
  );
  if (failed !== undefined) throw failed.reason;
}

/**
 * Refines the cards by the model of [start], in calls that run beside each other. An error thrown
 * is answered as `thrown` with the usage until then, which its record needs.
 */
async function refine(
  { sources, ask, material }: Refinement,
  start: Extract<RefinementStart, { kind: "started" }>,
  apiKey: string,
  caller: Caller,
) {
  const { deps, started } = caller;
  const { model } = start;
  const adapter = ADAPTERS[model.provider];
  const tools = [refineTool(ask.kind)];
  const revision = new Revision(sources, ask.kind, deps);
  const photo = material?.kind === "photo" ? material.address : null;
  let usage = ZERO;
  const failures: Failure[] = [];

  /** One model call over [messages], its usage counted however it ends. */
  const call = async (
    messages: readonly unknown[],
    effort: Effort,
  ): Promise<CallResult | Failure> => {
    const left = REFINE_LIMIT_MS - (deps.now() - started);
    if (left < MIN_CALL_MS) return { outcome: "time_limit" };
    const body = JSON.stringify(adapter.body({
      configuration: {
        id: start.configurationId,
        provider: model.provider,
        model: model.model,
        promptVersionId: 0,
        prompt: REFINE_PROMPT,
        webSearch: false,
        maxSearches: 0,
        effort,
      },
      system: REFINE_PROMPT,
      messages,
      tools,
      resent: false,
    }));
    const broke = (used: CallUsage, provider: ProviderFailure): Failure => {
      // A photo is not charged by its bytes.
      const least = withInputAtLeast(
        used,
        photo === null ? body : body.replace(photo.split(",")[1] ?? "", ""),
      );
      usage = plus(usage, {
        ...least,
        inputTokens: least.inputTokens +
          (photo === null || used.inputTokens > 0
            ? 0
            : ASSISTANT_PHOTO_ESTIMATE_TOKENS),
      });
      return {
        outcome: deps.now() - started >= REFINE_LIMIT_MS
          ? "time_limit"
          : "model_error",
        provider,
      };
    };
    let response;
    try {
      response = await deps.fetch(adapter.url, {
        method: "POST",
        signal: deps.timeout(left),
        headers: adapter.headers(apiKey),
        body,
      });
    } catch (error) {
      if (!fetchFailed(error)) throw error;
      return broke(NO_USAGE, { status: null, code: null });
    }
    if (!response.ok || response.body === null) {
      const provider = await refusalOf(response);
      usage = plus(usage, NO_USAGE);
      return { outcome: "model_error", provider };
    }
    let result;
    try {
      result = await adapter.read(sseEvents(response.body), () => {});
    } catch (error) {
      if (!(error instanceof StreamError)) throw error;
      return broke(error.usage, { status: response.status, code: error.code });
    }
    usage = plus(usage, result.usage);
    return result.stop === "cut" ? { outcome: "cut" } : result;
  };

  /**
   * Refines [batch], asking once more for what came back wrong or was not spoken of; a cut answer
   * halves it once. An answer that is none is not shown to the second call, which would repeat it:
   * the turn is asked afresh, a step deeper.
   */
  const work = async (
    batch: readonly Source[],
    halves: boolean,
  ): Promise<void> => {
    const inBatch = new Set(batch.map(({ number }) => number));
    const turn = adapter.history([{
      role: "user",
      text: refineTurn(
        ask,
        batch.map(viewOf),
        // Only the user's own line can be about cards beside each other.
        ask.kind === "text"
          ? sources.filter(({ number }) => !inBatch.has(number)).map((
            { number, front },
          ) => ({ number, front }))
          : [],
        material === null
          ? null
          : material.kind === "text"
          ? material.text
          : "The photo of this turn.",
      ),
      ...(photo === null ? {} : { photo }),
    }]);
    let messages: readonly unknown[] = turn;
    // What a student would not know is a judgement, which is steadier when it is thought over.
    let effort = ask.kind === "easier" ? deeper(model) : model.effort;
    let pending: readonly number[] = [...inBatch];
    for (let round = 0; round < 2; round++) {
      const result = await call(messages, effort);
      if ("outcome" in result) {
        if (result.outcome === "cut" && halves && batch.length > 1) {
          const middle = Math.ceil(batch.length / 2);
          await allDone([
            work(batch.slice(0, middle), false),
            work(batch.slice(middle), false),
          ]);
          return;
        }
        failures.push(result);
        break;
      }
      const answers = result.toolCalls.filter(({ name }) =>
        name === REFINE_TOOL
      );
      if (answers.length === 0) {
        failures.push({ outcome: "model_error" });
        break;
      }
      const faults = answers.map(({ input }) => revision.take(input, batch));
      const reasons = faults.flatMap((fault) => fault.reasons);
      const wrong = reasons.length > 0;
      if (round === 0 && !wrong && revision.untouched(batch)) {
        messages = turn;
        effort = deeper({ ...model, effort });
        continue;
      }
      const unsaid = round === 0 ? revision.unsaid(batch) : [];
      if (!wrong && unsaid.length === 0) return;
      pending = [...faults.flatMap((fault) => fault.numbers), ...unsaid];
      if (round === 1) failures.push({ outcome: "model_error" });
      const again = [
        ...(wrong
          ? [
            `Taken, but for what follows. Send that alone again, put right, or leave it: ${
              reasons.join("; ")
            }.`,
          ]
          : []),
        ...(unsaid.length > 0 ? [askUnsaid(unsaid)] : []),
      ];
      messages = [
        ...messages,
        ...result.messages,
        ...adapter.toolResults(result.toolCalls.map((toolCall) => ({
          call: toolCall,
          content: again.join("\n"),
          isError: wrong,
        }))),
      ];
    }
    revision.fail(pending);
  };

  const batches = ask.kind === "more"
    ? [[...sources]]
    : batchesOf(sources.filter(({ open }) => open), BATCH.cards, BATCH.text);
  let thrown: { readonly error: unknown } | null = null;
  try {
    await allDone(batches.map((batch) => work(batch, ask.kind !== "more")));
  } catch (error) {
    thrown = { error };
  }
  return { revision, usage, failures, thrown };
}

/** Answers a refinement: its changes, or why there are none. */
export async function refineRequest(caller: Caller): Promise<Answer> {
  const { deps, entry } = caller;
  const body = await readBody(caller.request, MAX_REQUEST_BYTES, entry);
  if ("answer" in body) return body.answer;
  const read = readRefinement(body.body);
  if (read.kind === "bad_request") return refusal(400, read.kind, entry);
  if (read.kind === "unsupported_type") return refusal(415, read.kind, entry);
  if (read.kind === "too_large") {
    return refusal(413, read.kind, entry, { what: read.what, max: read.max });
  }
  const suspended = await refuseSuspended(caller);
  if (suspended !== null) return suspended;
  // A caller who leaves does not end what was begun, so that it is recorded and holds up no other.
  const done = answerRefinement(read.refinement, caller);
  deps.background(done.then(() => {}, () => {}));
  return await done;
}

/** Begins [refinement], runs it, records how it ended and answers it. */
async function answerRefinement(
  refinement: Refinement,
  caller: Caller,
): Promise<Answer> {
  const { deps, service, entry, userId, started } = caller;
  let start;
  try {
    start = await beginRefinement(
      userId,
      refinement.setIds,
      refinement.material?.kind === "photo",
      service,
    );
  } catch (error) {
    if (error instanceof SupabaseError) {
      return refusal(503, "unavailable", entry);
    }
    throw error;
  }
  if (start.kind === "not_configured") return refusal(503, start.kind, entry);
  const planned = { ...entry, plan: start.plan };
  switch (start.kind) {
    case "not_open":
    case "plan_required":
      return refusal(403, start.kind, planned);
    case "set_not_found":
      return refusal(404, start.kind, planned);
    case "unavailable":
      return refusal(503, start.kind, planned);
    case "month_limit":
    case "busy":
      return refusal(429, start.kind, planned);
    case "refine_limit":
      return refusal(429, start.kind, planned, {
        limit: start.setLimit,
        used: start.used,
      });
    case "rate_limited":
      return refusal(429, start.kind, planned, {
        token_budget: start.tokenBudget,
        tokens_used: start.tokensUsed,
      });
  }
  let apiKey;
  try {
    apiKey = await deps.keys.get(start.model.provider);
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    apiKey = null;
  }
  const ran = apiKey === null
    ? null
    : await refine(refinement, start, apiKey, caller);
  const usage = ran?.usage ?? ZERO;
  const thrown = ran?.thrown ?? null;
  const changed = thrown === null && (ran?.revision.any ?? false);
  const failure: Failure | undefined = ran === null || thrown !== null
    ? { outcome: "model_error" }
    : ran.failures[0];
  const outcome: Outcome = changed || failure === undefined
    ? "ok"
    : failure.outcome;
  let recorded = true;
  try {
    await finishRefinement(
      start.messageId,
      changed,
      outcome,
      usage,
      deps.now() - started,
      service,
    );
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    recorded = false;
  }
  if (thrown !== null) throw thrown.error;
  const line = {
    ...planned,
    provider: start.model.provider,
    model: start.model.model,
    model_calls: usage.modelCalls,
    input_tokens: usage.inputTokens,
    output_tokens: usage.outputTokens,
    reasoning_tokens: usage.reasoningTokens,
    cache_read_tokens: usage.cacheReadTokens,
    cache_write_tokens: usage.cacheWriteTokens,
    web_search_requests: 0,
    outcome_recorded: recorded,
    ...(ran === null ? {} : { left_cards: ran.revision.left }),
    ...failureFields(failure?.provider),
  };
  if (ran === null) return refusal(503, "unavailable", line);
  if (!changed) {
    return failure === undefined
      ? refusal(422, "no_changes", line)
      : refusal(502, "model_error", line);
  }
  return {
    response: Response.json({
      ...ran.revision.answer(),
      refines: refinement.setIds === null
        ? null
        : { limit: start.setLimit, used: start.used + 1 },
    }),
    entry: { ...line, outcome: "ok" },
  };
}
