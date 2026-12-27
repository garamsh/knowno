/**
 * The photo jobs' worker (ADR 0198): one invocation of `POST /assistant/jobs/work` reads photos off
 * the queue in three lanes, each photo read by the model its step names, for as long as the platform's wall clock leaves room for a whole read, and then hands what is left to
 * a fresh invocation.
 */

import { type SupabaseDeps, SupabaseError } from "../_shared/auth.ts";
import type { Keys } from "../_shared/keys.ts";
import {
  type Answer,
  type Call,
  failureFields,
  type LogEntry,
  refusal,
} from "./answer.ts";
import {
  clearJob,
  deleteObjects,
  finishStep,
  MAX_READING,
  nextStep,
  type Step,
  type StepOutcome,
  type StepUsage,
  unclearedJobs,
  unreadPhotos,
  UNSURE_HEADING,
} from "./jobs.ts";
import {
  ADAPTERS,
  type CallUsage,
  fetchFailed,
  NO_USAGE,
  type ProviderFailure,
  refusalOf,
  sseEvents,
  StreamError,
} from "./providers.ts";
import {
  dropCopy,
  pixelsAt,
  type ShownPhoto,
  shownPhoto,
} from "./shown_photo.ts";
import {
  jpegAddress,
  liesAs,
  LYING_RULE,
  QUARTERS,
  turned,
} from "./upright.ts";

/**
 * How long one invocation takes steps for, under the 150 s wall clock of the Free plan and the
 * 400 s of paid ones (Supabase's Edge Function limits), as a message's turn is.
 */
export const WORK_LIMIT_MS = 120_000;
/** How long one photo's read may take; a step begins only while this much of the work's time is left. */
export const STEP_LIMIT_MS = 60_000;
/**
 * The least of a step's time a photo is read with once it is prepared, which waits for the photos
 * before it: with less, no call is made that would be charged and broken off.
 */
export const MIN_READ_MS = 30_000;
/**
 * The input tokens a photo read that fails after its request was sent is charged: 4,784, the most
 * visual tokens Anthropic's documentation gives an image on any model (ADR 0219), as
 * `private.assistant_photo_estimate_tokens` holds it for the sweep's closing of a killed step.
 */
export const ASSISTANT_PHOTO_ESTIMATE_TOKENS = 4784;
/** How many photos one invocation reads at once, as the database lets a user's steps run. */
export const LANES = 3;
/** How long a lane waits when every queued photo is hidden, being read or waiting its turn. */
export const IDLE_MS = 5_000;

/** The instructions a photo's read is sent; the job's own instructions follow in the user turn. */
export const READING_PROMPT =
  `You read one photo of a learner's study material, so that 말랑이 can build notes and cards from it with the learner afterwards.
Write down what the page teaches, faithfully and completely, in Markdown:
- keep its headings and sections, such as a unit or a chapter, as headings;
- lists as lists, and tables as Markdown tables with their rows and columns;
- each word or term with its meaning, example or note as the page gives them;
- every map and diagram, however small and also where the text beside it seems to say the same, under a heading of its own and in sentences: for each arrow, from where to where it goes and what it carries; for each label, what it belongs to;
- handwriting, highlights and marks the learner made, noted as such;
- a part you cannot read as [?], never as a guess.
Write only what the photo holds: do not make cards, summarise, translate or add facts.
Then look over what you wrote down, the handwriting first, and always end with a section headed "${UNSURE_HEADING}": one line for each place that teaches something and that you could not read, or whose words as you wrote them make no sense together. Say where on the page it is and what it is about, from its title or the words around it, in the page's language. A place you did read is not one, however small or faint it is, nor is an answer key or a page number. When there is none, write "none".`;

/** A photo's first read, which also asks how the photo lies. */
const ASKING_PROMPT = `${READING_PROMPT}\n\n${LYING_RULE}`;

/** How many times a photo is turned and asked for again before it is read as it lies. */
const MAX_TURNS_TRIED = 2;
/**
 * The largest photo sent again in a request's body: base64 makes it the 5 MB that Anthropic's vision
 * guide gives as the most for one image on Amazon Bedrock, the lowest of its platforms' limits.
 */
const MAX_TURNED_BYTES = 3_750_000;

export type WorkerDeps = {
  readonly supabase: SupabaseDeps;
  readonly fetch: typeof fetch;
  readonly keys: Keys;
  readonly now: () => number;
  readonly timeout: (ms: number) => AbortSignal;
  readonly wait: (ms: number) => Promise<void>;
  readonly log: (entry: LogEntry) => void;
};

/**
 * Asks the function to run the worker, as `POST /assistant/jobs/work` with the service-role key;
 * answers whether it was started. A worker already running is no reason not to: each takes its own
 * photos off the queue.
 */
export async function kick(supabase: SupabaseDeps): Promise<boolean> {
  try {
    const response = await supabase.fetch(
      `${supabase.url}/functions/v1/assistant/jobs/work`,
      {
        method: "POST",
        headers: {
          apikey: supabase.serviceRoleKey,
          Authorization: `Bearer ${supabase.serviceRoleKey}`,
        },
      },
    );
    await response.body?.cancel();
    return response.ok;
  } catch (error) {
    if (!fetchFailed(error)) throw error;
    return false;
  }
}

/** What a read of one photo came to. */
type Read = {
  readonly outcome: StepOutcome;
  /** The model calls it took. */
  readonly calls: number;
  readonly usage: StepUsage;
  readonly reading: string | null;
  /** Seconds the provider asked to wait before the photo is read again, when it refused with 429 or 529. */
  readonly retryAfter?: number;
  /** How the provider refused or broke off the read, for the log. */
  readonly failure?: ProviderFailure;
};

/**
 * The seconds a provider's `Retry-After` asks for, from [header], which is a count of seconds or an
 * HTTP date (RFC 9110 section 10.2.3; OpenRouter's, Anthropic's and OpenAI's documentation give
 * seconds, ADR 0221); undefined for no header or one that is neither. A date in the past is 0.
 */
export function retryAfterSeconds(
  header: string | null,
  now: number,
): number | undefined {
  const value = header?.trim() ?? "";
  if (/^\d{1,9}$/.test(value)) return Number(value);
  const at = /^[A-Za-z]/.test(value) ? Date.parse(value) : NaN;
  if (Number.isNaN(at)) return undefined;
  return Math.max(0, Math.ceil((at - now) / 1000));
}

/** The provider statuses that refuse a call for now and may carry `Retry-After`. */
const BUSY_STATUSES: readonly number[] = [429, 529];

const counted = (call: CallUsage): StepUsage => ({
  inputTokens: call.inputTokens,
  outputTokens: call.outputTokens,
  reasoningTokens: call.reasoningTokens,
  cacheReadTokens: call.cacheReadTokens,
  cacheWriteTokens: call.cacheWriteTokens,
});

const NOTHING: StepUsage = counted(NO_USAGE);

const NOT_SENT: Read = {
  outcome: "not_sent",
  calls: 0,
  usage: NOTHING,
  reading: null,
};

const sum = (a: StepUsage, b: StepUsage): StepUsage => ({
  inputTokens: a.inputTokens + b.inputTokens,
  outputTokens: a.outputTokens + b.outputTokens,
  reasoningTokens: a.reasoningTokens + b.reasoningTokens,
  cacheReadTokens: a.cacheReadTokens + b.cacheReadTokens,
  cacheWriteTokens: a.cacheWriteTokens + b.cacheWriteTokens,
});

/** The instructions the user gave the job, as the read's user turn carries them. */
function readingRequest(step: Step): string {
  const asked = step.instructions.trim();
  return `This is photo ${step.position} of the photos the learner sent.${
    asked === ""
      ? ""
      : `\nWhat the learner asked of the photos as a whole, for what to notice: ${asked}`
  }`;
}

/** One call that reads the photo at [address] by [prompt], within [limitMs]. */
async function readOnce(
  step: Step,
  address: string,
  prompt: string,
  apiKey: string,
  limitMs: number,
  deps: WorkerDeps,
): Promise<Read> {
  const adapter = ADAPTERS[step.provider];
  const started = deps.now();
  const body = JSON.stringify(adapter.body({
    configuration: {
      id: step.configurationId,
      provider: step.provider,
      model: step.model,
      promptVersionId: 0,
      prompt,
      webSearch: false,
      maxSearches: 0,
      effort: step.effort,
    },
    system: prompt,
    messages: adapter.history([{
      role: "user",
      text: readingRequest(step),
      photo: address,
    }]),
    tools: [],
    resent: false,
  }));
  const broke = (reported: CallUsage, failure: ProviderFailure): Read => ({
    outcome: deps.now() - started >= limitMs ? "time_limit" : "model_error",
    calls: 1,
    usage: counted({
      ...reported,
      inputTokens: Math.max(
        reported.inputTokens,
        ASSISTANT_PHOTO_ESTIMATE_TOKENS,
      ),
    }),
    reading: null,
    failure,
  });
  let response;
  try {
    response = await deps.fetch(adapter.url, {
      method: "POST",
      signal: deps.timeout(limitMs),
      headers: adapter.headers(apiKey),
      body,
    });
  } catch (error) {
    if (!fetchFailed(error)) throw error;
    return broke(NO_USAGE, { status: null, code: null });
  }
  if (!response.ok || response.body === null) {
    const failure = await refusalOf(response);
    const asked = BUSY_STATUSES.includes(response.status)
      ? retryAfterSeconds(response.headers.get("retry-after"), deps.now())
      : undefined;
    return {
      outcome: "model_error",
      calls: 1,
      usage: NOTHING,
      reading: null,
      failure,
      ...(asked === undefined ? {} : { retryAfter: asked }),
    };
  }
  let text = "";
  let result;
  try {
    result = await adapter.read(sseEvents(response.body), (event) => {
      if (event.kind === "text") text += event.delta;
    });
  } catch (error) {
    if (!(error instanceof StreamError)) throw error;
    return broke(error.usage, { status: response.status, code: error.code });
  }
  return {
    outcome: result.stop === "cut" ? "cut" : "ok",
    calls: 1,
    usage: counted(result.usage),
    reading: text,
  };
}

/**
 * Reads [step]'s photo with the model it names. A photo the model says lies on its side is turned and
 * asked for again, up to `MAX_TURNS_TRIED` times, each answer added to the turn before: a model that
 * takes left for right then sees the page upside down, and says so. Only a page it then calls upright
 * is read turned; any other is read as it lies, so a wrong word on how it lies costs calls and never
 * the page.
 */
async function read(step: Step, deps: WorkerDeps): Promise<Read> {
  const started = deps.now();
  const late = () => deps.now() - started > STEP_LIMIT_MS - MIN_READ_MS;
  let apiKey;
  let photo;
  try {
    apiKey = await deps.keys.get(step.provider);
    if (apiKey === null) return NOT_SENT;
    photo = await shownPhoto(step, deps, late);
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    return NOT_SENT;
  }
  if (photo === null) return { ...NOT_SENT, outcome: "unreadable" };
  try {
    return late()
      ? NOT_SENT
      : await readShown(step, photo, apiKey, started, late, deps);
  } finally {
    if (photo.copied) await forgetCopy(step, started, deps);
  }
}

/**
 * Deletes the copy of [step]'s photo, now read. One Storage does not delete is logged and goes with
 * the job's photos, or with the uploads no job names once it is 24 hours old.
 */
async function forgetCopy(
  step: Step,
  started: number,
  deps: WorkerDeps,
): Promise<void> {
  try {
    await dropCopy(step, deps);
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    unavailable(deps, started);
  }
}

/**
 * Reads [step]'s photo at [address], turning it as `read` says, within the step's time from
 * [started]. A photo it is [late] for once its bytes are had to be turned is `not_sent`, charged the
 * calls made before.
 */
async function readShown(
  step: Step,
  { address }: ShownPhoto,
  key: string,
  started: number,
  late: () => boolean,
  deps: WorkerDeps,
): Promise<Read> {
  let calls = 0;
  let usage = NOTHING;
  const attempt = async (photo: string, prompt: string) => {
    const left = Math.max(1, STEP_LIMIT_MS - (deps.now() - started));
    const one = await readOnce(step, photo, prompt, key, left, deps);
    calls += one.calls;
    usage = sum(usage, one.usage);
    return one;
  };
  const kept = (done: Read, reading: string | null): Read => ({
    ...done,
    calls,
    usage,
    reading: reading && [...reading].slice(0, MAX_READING).join(""),
  });
  let photo: Uint8Array | null = null;
  let quarters = 0;
  let shown = address;
  for (let turns = 0; turns <= MAX_TURNS_TRIED; turns++) {
    const one = await attempt(shown, ASKING_PROMPT);
    if (turns === 0 && one.reading === null) return kept(one, null);
    const { lies, reading } = liesAs(one.reading ?? "");
    // As it was sent, a photo is read whichever way it lies unless the model says to turn it.
    if (
      lies === "top" || (turns === 0 && (lies === null || lies === "unsure"))
    ) {
      return kept(one, reading);
    }
    if (lies === null || lies === "unsure") break;
    quarters = (quarters + QUARTERS[lies]) % 4;
    if (photo === null) {
      photo = await pixelsAt(address, deps, late);
      if (late()) return kept(NOT_SENT, null);
    }
    const set = photo === null || photo.length > MAX_TURNED_BYTES ||
        quarters === 0
      ? null
      : turned(photo, quarters);
    if (set === null) break;
    shown = jpegAddress(set);
  }
  const plain = await attempt(address, READING_PROMPT);
  return kept(plain, plain.reading);
}

/** Logs the line of a call to Supabase that failed, one the queue and the sweep outlive. */
function unavailable(deps: WorkerDeps, started: number): void {
  deps.log({
    route: "work",
    user_id: null,
    plan: null,
    provider: null,
    model: null,
    model_calls: null,
    input_tokens: null,
    output_tokens: null,
    reasoning_tokens: null,
    cache_read_tokens: null,
    cache_write_tokens: null,
    web_search_requests: null,
    latency_ms: Math.round(deps.now() - started),
    outcome_recorded: null,
    outcome: "unavailable",
  });
}

/**
 * Deletes the photos of every job that ended and still has them, which a job ending in SQL leaves
 * and a failed deletion left before; one that fails is logged and the others go on.
 */
async function clearEnded(deps: WorkerDeps, started: number): Promise<void> {
  let ended;
  try {
    ended = await unclearedJobs(deps.supabase);
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    unavailable(deps, started);
    return;
  }
  for (const job of ended) {
    try {
      await clearJob(job.userId, job.jobId, deps.supabase);
    } catch (error) {
      if (!(error instanceof SupabaseError)) throw error;
      unavailable(deps, started);
    }
  }
}

/** The most batches of unread uploads one invocation deletes, 100 uploads each. */
const UNREAD_BATCHES = 10;

/**
 * Deletes the uploads older than 24 hours that no job names, which a photo never sent to a job
 * leaves; a failure is logged, and the next invocation lists them again.
 */
async function clearUnread(deps: WorkerDeps, started: number): Promise<void> {
  try {
    for (let batch = 0; batch < UNREAD_BATCHES; batch++) {
      const names = await unreadPhotos(deps.supabase);
      await deleteObjects(names, deps.supabase);
      if (names.length < 100) return;
    }
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    unavailable(deps, started);
  }
}

/** Reads [step]'s photo and records it, which charges it; logs one line. */
async function take(step: Step, deps: WorkerDeps): Promise<void> {
  const started = deps.now();
  const done = await read(step, deps);
  let recorded = true;
  let ended = false;
  try {
    const after = await finishStep(
      step.stepId,
      done.outcome,
      done.usage,
      deps.now() - started,
      done.outcome === "ok" || done.outcome === "cut" ? done.reading : null,
      done.retryAfter ?? null,
      deps.supabase,
    );
    ended = after.job !== "running";
  } catch (error) {
    if (!(error instanceof SupabaseError)) throw error;
    recorded = false;
  }
  if (ended) {
    try {
      await clearJob(step.userId, step.jobId, deps.supabase);
    } catch (error) {
      if (!(error instanceof SupabaseError)) throw error;
      unavailable(deps, started);
    }
  }
  deps.log({
    route: "work",
    user_id: step.userId,
    plan: step.plan,
    provider: step.provider,
    model: step.model,
    model_calls: done.calls,
    input_tokens: done.usage.inputTokens,
    output_tokens: done.usage.outputTokens,
    reasoning_tokens: done.usage.reasoningTokens,
    cache_read_tokens: done.usage.cacheReadTokens,
    cache_write_tokens: done.usage.cacheWriteTokens,
    web_search_requests: 0,
    latency_ms: Math.round(deps.now() - started),
    outcome_recorded: recorded,
    outcome: done.outcome,
    ...failureFields(done.failure),
  });
}

/**
 * Reads photos off the queue from [started] until none is queued or the work's time leaves no room
 * for a whole read, deletes the photos of the jobs that ended and the uploads no job read, and then, with photos still queued,
 * asks for a fresh invocation.
 */
export async function work(deps: WorkerDeps, started: number): Promise<void> {
  let outOfTime = false;
  const lane = async () => {
    for (;;) {
      if (deps.now() - started > WORK_LIMIT_MS - STEP_LIMIT_MS) {
        outOfTime = true;
        return;
      }
      const next = await nextStep(deps.supabase);
      if (next.kind === "step") await take(next.step, deps);
      else if (next.pending === 0) return;
      else await deps.wait(IDLE_MS);
    }
  };
  const lanes = await Promise.allSettled(
    Array.from({ length: LANES }, lane),
  );
  for (const ended of lanes) {
    if (ended.status !== "rejected") continue;
    if (!(ended.reason instanceof SupabaseError)) throw ended.reason;
    unavailable(deps, started);
  }
  await clearEnded(deps, started);
  await clearUnread(deps, started);
  // When Supabase did not answer, the queue keeps every photo and the next poll of a job asks again.
  if (outOfTime && lanes.every((ended) => ended.status === "fulfilled")) {
    await kick(deps.supabase);
  }
}

/** Whether [a] and [b] are the same text, compared in a time that does not depend on where they differ. */
function sameText(a: string, b: string): boolean {
  const left = new TextEncoder().encode(a);
  const right = new TextEncoder().encode(b);
  let differ = left.length ^ right.length;
  for (let i = 0; i < Math.max(left.length, right.length); i++) {
    differ |= (left[i] ?? 0) ^ (right[i] ?? 0);
  }
  return differ === 0;
}

/**
 * `POST /assistant/jobs/work` with the service-role key as bearer: runs the worker after the
 * response, which answers 202.
 */
export function workRequest(call: Call): Answer {
  const { request, deps, config, service, entry, started, log } = call;
  const bearer = request.headers.get("Authorization")?.match(
    /^Bearer (\S+)$/,
  )?.[1];
  if (bearer === undefined || !sameText(bearer, config.serviceRoleKey)) {
    return refusal(401, "unauthenticated", entry);
  }
  deps.background(
    work({
      supabase: service,
      fetch: deps.fetch,
      keys: deps.keys,
      now: deps.now,
      timeout: deps.timeout,
      wait: deps.wait,
      log: deps.log,
    }, started).catch((error) => {
      log(entry);
      throw error;
    }),
  );
  return {
    response: Response.json({ working: true }, { status: 202 }),
    entry: { ...entry, outcome: "working" },
  };
}
