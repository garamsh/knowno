import "server-only";

import { validate as isUuid } from "uuid";

import {
  functionHeaders,
  functionUrl,
  isFromElsewhere,
  readUserRequest,
  refusal,
} from "@/supabase/function";
import { field } from "@/supabase/row";

import { ownerHeader } from "./import-owner";

/** The upload bound: the browser prepares every photo under it. */
const maxUploadBytes = 3 * 1024 * 1024;

/** The most a cursor may hold on its way through, so that the function decides what it refuses. */
const maxCursorBytes = 256 * 1024;

/**
 * How long a request waits for the function: past its worst case, a retry started by 75 s that
 * times out at 60 s, about 135 s (ADR 0130), and under the Edge Function's 150 s wall clock.
 */
const extractionTimeoutMs = 145_000;

/** How long a photo read again waits: the function answers one within 90 s. */
const rereadTimeoutMs = 100_000;

/**
 * What the function answered one request of a photo: its status and body, as they came, and the
 * `Retry-After` beside them where it sent one.
 */
type Answer = { status: number; body: unknown; retryAfter?: string };

/**
 * Reads the photo [request] holds in its body with the extraction function, as the verified user,
 * once that is the one the import is of (`import-owner.ts`), and without a browser CORS request, and streams each of the function's answers as an `answer`
 * event as it comes: where one left the page unread past its cards, the next reads on from there
 * with the same photo (ADR 0138). The browser going away stops it: the function is not asked for
 * the rest of the page, and nothing of what it read is kept here. With `reread` in its address, the
 * set of the cards made of the photo, the photo is read again from its start for new ones. With
 * `Photo-Length` among its headers the photo ends there, and the body's rest is the cursor of an
 * answer before, which it is read on from.
 */
export async function streamPhoto(request: Request): Promise<Response> {
  if (isFromElsewhere(request)) return refusal(403, "forbidden");
  const reread = new URL(request.url).searchParams.get("reread");
  if (reread !== null && !isUuid(reread)) return refusal(400, "bad_request");
  const said = request.headers.get("Photo-Length");
  const length = said === null ? null : Number(said);
  if (length !== null && !(Number.isSafeInteger(length) && length >= 0))
    return refusal(400, "bad_request");
  const received = await readUserRequest(
    request,
    length === null ? maxUploadBytes : maxUploadBytes + maxCursorBytes,
    request.headers.get(ownerHeader),
  );
  if ("refused" in received) return received.refused;
  const bytes = received.body.subarray(0, length ?? undefined);
  if (bytes.length > maxUploadBytes) return refusal(413, "too_large");
  if (!isPhoto(bytes)) return refusal(415, "unsupported_type");
  const cursor = length === null ? null : new TextDecoder().decode(received.body.subarray(length));
  const left = new AbortController();
  const answers = readOn(
    bytes,
    cursor,
    reread,
    received.token,
    AbortSignal.any([request.signal, left.signal]),
  );
  const encoder = new TextEncoder();
  return new Response(
    new ReadableStream<Uint8Array>({
      async pull(controller) {
        const next = await answers.next();
        if (next.done) controller.close();
        else
          controller.enqueue(
            encoder.encode(`event: answer\ndata: ${JSON.stringify(next.value)}\n\n`),
          );
      },
      cancel() {
        left.abort();
      },
    }),
    { headers: { "Content-Type": "text/event-stream", "Cache-Control": "no-store" } },
  );
}

/** Whether [bytes] begin as a JPEG, a PNG or a WebP does. */
function isPhoto(bytes: Uint8Array): boolean {
  const starts = (text: string, at = 0) =>
    Array.from(text).every((char, index) => bytes[at + index] === char.charCodeAt(0));
  return starts("\xff\xd8\xff") || starts("\x89PNG") || (starts("RIFF") && starts("WEBP", 8));
}

/**
 * The function's answers to the photo of [bytes], read on [from] a cursor or from its start, the
 * last the one that names no more to read.
 */
async function* readOn(
  bytes: Uint8Array,
  from: string | null,
  reread: string | null,
  token: string,
  signal: AbortSignal,
): AsyncGenerator<Answer> {
  const image = Buffer.from(bytes).toString("base64");
  let cursor = from;
  do {
    const answer = await ask({
      image,
      unread: true,
      ...(cursor === null ? {} : { cursor }),
      ...(reread === null ? {} : { reread }),
    });
    if (!answer) return;
    yield answer;
    const next = field(answer.body, "cursor");
    cursor =
      answer.status === 200 && field(answer.body, "partial") === true && typeof next === "string"
        ? next || null
        : null;
  } while (cursor !== null);

  /**
   * The answer to [body], a 503 for none, or null once the browser has gone. Logs one line with
   * the function's status and latency, never the image, cursor or token.
   */
  async function ask(body: Record<string, unknown>): Promise<Answer | null> {
    const started = Date.now();
    let attempts = 0;
    let status: number | "timeout" | "unreachable" | "left" = "unreachable";
    let answer: Answer = { status: 503, body: { error: "unreachable" } };
    // A request whose connection was never made cannot have reached the function, so it is sent
    // once more; one that broke later, a timeout or any answer is not, since the function counts a
    // photo before calling the model.
    // A photo may be read again only so often, so that is sent once whatever comes.
    const most = reread === null ? 2 : 1;
    let unsent = true;
    while (attempts < most && unsent) {
      attempts += 1;
      unsent = false;
      try {
        const response = await fetch(functionUrl("extract-cards"), {
          method: "POST",
          headers: functionHeaders(token),
          body: JSON.stringify(body),
          signal: AbortSignal.any([
            signal,
            AbortSignal.timeout(reread === null ? extractionTimeoutMs : rereadTimeoutMs),
          ]),
        });
        const retryAfter = response.headers.get("Retry-After");
        answer = {
          status: response.status,
          body: await response.json().catch(() => null),
          ...(retryAfter !== null && { retryAfter }),
        };
        status = response.status;
      } catch (cause) {
        if (signal.aborted) status = "left";
        else if (cause instanceof DOMException && cause.name === "TimeoutError") status = "timeout";
        else unsent = neverConnected(cause);
      }
    }
    const cards = field(answer.body, "cards");
    console.info(
      JSON.stringify({
        event: "read_photo",
        status,
        ms: Date.now() - started,
        attempts,
        resumed: "cursor" in body,
        reread: reread !== null,
        bytes: bytes.length,
        cards: status === 200 && Array.isArray(cards) ? cards.length : 0,
      }),
    );
    return status === "left" ? null : answer;
  }
}

/** What a `fetch` fails with where the address refused it, was not found, or did not take it in time. */
const connectFailures = new Set<unknown>([
  "ECONNREFUSED",
  "ENOTFOUND",
  "EAI_AGAIN",
  "UND_ERR_CONNECT_TIMEOUT",
]);

/** Whether the `fetch` that failed with [error] surely never had a connection to send on. */
function neverConnected(error: unknown): boolean {
  const cause = field(error, "cause");
  // Node gathers the failures of several addresses only where it could connect to none.
  return cause instanceof AggregateError || connectFailures.has(field(cause, "code"));
}
