/**
 * The function's calls to OpenRouter as the eval lets them through: the body the function built, with
 * the photo's bytes in place of its fake address and the routing the eval pins, each call reserved in
 * the ledger before it is sent and settled by the usage OpenRouter reports.
 */

import {
  MAX_OUTPUT_TOKENS,
  OPENROUTER_URL,
  sseEvents,
} from "../../../supabase/functions/assistant/providers.ts";
import { costOf, type Ledger, type Price, type Tokens } from "./spend.ts";

/** A model the eval runs, and how OpenRouter is told to route it. */
export type Candidate = {
  readonly label: string;
  readonly model: string;
  readonly effort: "none" | "low" | "medium" | "high";
  /** The providers that may serve it; every call also asks for zero data retention. */
  readonly only: readonly string[];
  readonly tier?: "flex";
  readonly price: Price;
  /** What reads the photos in its place, when it does not read them itself. */
  readonly reader?: Candidate;
};

/** One call as it was made: who asked for it, what it used, cost and took. */
export type CallRecord = {
  readonly kind: "chat" | "photo";
  readonly status: number | null;
  readonly tokens: Tokens;
  /** What OpenRouter says it cost, null when it reported none. */
  readonly reportedUsd: number | null;
  /** What the price list says it cost. */
  readonly computedUsd: number;
  readonly ms: number;
  readonly provider: string | null;
  readonly tools: readonly string[];
  /** Each tool it called with its arguments, and what the tool the call before named answered. */
  readonly trace: readonly string[];
};

/** The most characters of one argument list or answer a trace keeps. */
const TRACED = 1500;

/** The most tokens an image takes: Anthropic's high-resolution cap (its vision guide). */
const IMAGE_TOKENS = 4784;
/** The fewest bytes a token is taken to hold: Korean text is about 3 bytes a syllable. */
const WORST_BYTES_PER_TOKEN = 2;

type Json = Record<string, unknown>;
const isJson = (value: unknown): value is Json =>
  typeof value === "object" && value !== null && !Array.isArray(value);
const count = (value: unknown) => typeof value === "number" ? value : 0;

/** The usage of a response's last event, or null when it reported none. */
export function usageOf(response: unknown): {
  tokens: Tokens;
  usd: number | null;
} | null {
  if (!isJson(response) || !isJson(response.usage)) return null;
  const usage = response.usage;
  const cached = isJson(usage.input_tokens_details)
    ? usage.input_tokens_details
    : {};
  const tools = isJson(usage.server_tool_use_details)
    ? usage.server_tool_use_details
    : {};
  const upstream = isJson(usage.cost_details)
    ? count(usage.cost_details.upstream_inference_cost)
    : 0;
  return {
    tokens: {
      input: count(usage.input_tokens),
      output: count(usage.output_tokens),
      cacheRead: count(cached.cached_tokens),
      cacheWrite: count(cached.cache_write_tokens),
      searches: count(tools.web_search_requests),
    },
    // A call through the account's own provider key is billed there, its cost reported apart.
    usd: typeof usage.cost === "number"
      ? usage.is_byok === true ? usage.cost + upstream : usage.cost
      : null,
  };
}

/** The most a call of [body] with [images] images can cost [candidate]. */
export function worstUsd(
  candidate: Candidate,
  body: string,
  images: number,
  searches: number,
): number {
  const input = Math.ceil(
    new TextEncoder().encode(body).length / WORST_BYTES_PER_TOKEN,
  ) + images * IMAGE_TOKENS;
  return input * Math.max(candidate.price.input, candidate.price.cacheWrite) +
    MAX_OUTPUT_TOKENS * candidate.price.output +
    searches * candidate.price.search;
}

/** The provider side of one case: its calls, and whether the cap stopped it. */
export class Provider {
  readonly calls: CallRecord[] = [];
  stopped = false;
  readonly #settling: Promise<void>[] = [];

  constructor(
    readonly candidate: Candidate,
    readonly ledger: Ledger,
    readonly note: string,
    /** The photo behind a fake Storage address, as a data address. */
    readonly photo: (address: string) => string,
    readonly send: typeof fetch,
    readonly now: () => number,
  ) {}

  /** Settles every call made so far. */
  async settled(): Promise<void> {
    await Promise.all(this.#settling);
  }

  /** The body the eval sends for the function's [body], and what it holds. */
  #routed(asked: Json): {
    text: string;
    images: number;
    bare: string;
    candidate: Candidate;
  } {
    let images = 0;
    // The input with each image's address as [address] answers it.
    const inputWith = (address: (given: string) => string) =>
      (Array.isArray(asked.input) ? asked.input : []).map((item: unknown) =>
        !isJson(item) || !Array.isArray(item.content) ? item : {
          ...item,
          content: item.content.map((part: unknown) =>
            isJson(part) && part.type === "input_image"
              ? { ...part, image_url: address(String(part.image_url)) }
              : part
          ),
        }
      );
    // A photo the function turned is in its request already; any other is behind an address of ours.
    const input = inputWith((given) => {
      images++;
      return given.startsWith("data:") ? given : this.photo(given);
    });
    const candidate = images > 0
      ? this.candidate.reader ?? this.candidate
      : this.candidate;
    const body: Json = {
      ...asked,
      model: candidate.model,
      reasoning: { effort: candidate.effort },
    };
    const sent = {
      ...body,
      provider: { only: candidate.only, zdr: true, data_collection: "deny" },
      ...(candidate.tier === undefined ? {} : { service_tier: candidate.tier }),
    };
    return {
      text: JSON.stringify({ ...sent, input }),
      images,
      bare: JSON.stringify({ ...sent, input: inputWith(() => "") }),
      candidate,
    };
  }

  readonly fetch: typeof fetch = async (_input, init) => {
    const body: unknown = JSON.parse(String(init?.body));
    if (!isJson(body)) throw new Error("the function sent no JSON object");
    const routed = this.#routed(body);
    const search = (Array.isArray(body.tools) ? body.tools : []).find(
      (tool: unknown) => isJson(tool) && tool.type === "openrouter:web_search",
    );
    const searches = isJson(search) && isJson(search.parameters)
      ? count(search.parameters.max_uses)
      : 0;
    const { candidate } = routed;
    const worst = worstUsd(
      candidate,
      routed.bare,
      routed.images,
      searches,
    );
    const settle = this.ledger.reserve(this.note, worst);
    if (settle === null) {
      this.stopped = true;
      // As a call that never reached the provider fails, which the function handles.
      throw new TypeError("the eval's cap stopped this call");
    }
    const started = this.now();
    const kind = routed.images > 0 ? "photo" as const : "chat" as const;
    const record = (
      status: number | null,
      used: ReturnType<typeof usageOf>,
      response: unknown,
    ) => {
      const tokens = used?.tokens ??
        { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, searches: 0 };
      const computedUsd = costOf(candidate.price, tokens);
      // A refused call is not billed; one that broke off without its usage may be, whole.
      settle(
        used === null
          ? status !== null && status >= 400 ? 0 : worst
          : used.usd ?? computedUsd,
      );
      const output = isJson(response) && Array.isArray(response.output)
        ? response.output
        : [];
      this.calls.push({
        kind,
        status,
        tokens,
        reportedUsd: used?.usd ?? null,
        computedUsd,
        ms: Math.round(this.now() - started),
        provider: isJson(response) && typeof response.provider === "string"
          ? response.provider
          : null,
        trace: [
          ...(Array.isArray(body.input) ? body.input.slice(-4) : []).flatMap(
            (item: unknown) =>
              isJson(item) && item.type === "function_call_output"
                ? [`= ${String(item.output).slice(0, TRACED)}`]
                : [],
          ),
          ...output.flatMap((item: unknown) =>
            isJson(item) && item.type === "function_call"
              ? [`${item.name} ${String(item.arguments).slice(0, TRACED)}`]
              : []
          ),
        ],
        tools: output.flatMap((item: unknown) =>
          isJson(item) && item.type === "function_call"
            ? [String(item.name)]
            : []
        ),
      });
    };
    let response;
    try {
      response = await this.send(OPENROUTER_URL, {
        ...init,
        body: routed.text,
      });
    } catch (error) {
      record(null, null, null);
      throw error;
    }
    if (!response.ok || response.body === null) {
      record(response.status, null, null);
      return response;
    }
    const [forFunction, forEval] = response.body.tee();
    this.#settling.push((async () => {
      let last: unknown = null;
      try {
        for await (const { data } of sseEvents(forEval)) {
          if (data.trim() === "[DONE]") break;
          const event: unknown = JSON.parse(data);
          if (isJson(event) && isJson(event.response)) last = event.response;
        }
      } catch {
        // A stream that breaks off is settled by what it had reported, or at its worst case.
      }
      record(response.status, usageOf(last), last);
    })());
    return new Response(forFunction, {
      status: response.status,
      headers: response.headers,
    });
  };
}
