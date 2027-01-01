import { loadMarkupEngine } from "@/design/markup-engine";
import { downscalePhoto } from "@/design/prepare-photo";
import { readEvents } from "@/supabase/event-stream";
import { field } from "@/supabase/row";

import { isOtherUser, ownerHeader } from "./import-owner";
import { type Candidate, parseCandidates } from "./photo-candidates";
import type { PhotoFailure } from "./photo-failure";
import { parseUnread, type UnreadPlace } from "./unread-place";

/** What one part of a photo's page gave, and the cursor the page goes on from after it. */
export type PhotoPart = {
  cards: Candidate[];
  /** The set the function made of the photo's cards, which refining them names; null for none. */
  setId: string | null;
  /** What could not be read; null after a photo's first part, which alone says. */
  unread: UnreadPlace[] | null;
  /** Whether the page held more cards than were made, which reading it again does not change. */
  cut: boolean;
  /** Null at the page's end. */
  cursor: string | null;
};

/**
 * Prepares any chosen photo as the phone's `downscalePhoto` does (`@/design/prepare-photo`); a
 * file the browser cannot decode or draw is `unreadable`, one too large even at the lowest quality
 * `refused`. It is turned by [turns] quarters to the right.
 */
export async function preparePhoto(file: Blob, turns = 0): Promise<File | PhotoFailure> {
  const prepared = await downscalePhoto(file, turns).catch(() => "unreadable" as const);
  return typeof prepared === "string" ? { kind: prepared } : prepared;
}

/** What the function said of a photo sent, or why that is not known. */
export type PhotoAnswer =
  { status: unknown; body: unknown; retryAfter: unknown } | { lost: "offline" | "service" };

/**
 * Sends the prepared [upload] of [owner]'s import to [address] and yields each answer to it as it
 * comes, until the caller has the last; `lost` where the connection ended before. Aborted through
 * [signal], it ends without a word. A [cursor] reads the page on from there.
 */
export async function* answersTo(
  address: string,
  upload: File,
  owner: string,
  signal: AbortSignal,
  cursor: string | null = null,
): AsyncGenerator<PhotoAnswer> {
  try {
    // The cards' text is read by the engine, which the browser loads as the page opens.
    await loadMarkupEngine();
    const response = await fetch(address, {
      method: "POST",
      headers: {
        "Content-Type": upload.type,
        [ownerHeader]: owner,
        ...(cursor !== null && { "Photo-Length": String(upload.size) }),
      },
      body: cursor === null ? upload : new Blob([upload, cursor]),
      signal,
    });
    if (response.status !== 200 || !response.body) {
      yield {
        status: response.status,
        body: await response.json().catch(() => null),
        retryAfter: null,
      };
      return;
    }
    for await (const event of readEvents(response.body)) {
      if (event.name !== "answer") continue;
      const answer: unknown = JSON.parse(event.data);
      yield {
        status: field(answer, "status"),
        body: field(answer, "body"),
        retryAfter: field(answer, "retryAfter"),
      };
    }
  } catch (cause) {
    if (signal.aborted) return;
    if (cause instanceof SyntaxError) {
      yield { lost: "service" };
      return;
    }
  }
  // The connection ended before the page did.
  if (!signal.aborted) yield { lost: "offline" };
}

/** How long a function too busy to take a photo asks to rest, in ms: 10 s unless [said]. */
export function restOf(said: unknown): number {
  const seconds = typeof said === "string" && /^\d{1,9}$/u.test(said) ? Number(said) : 0;
  return 1000 * Math.min(30, seconds || 10);
}

/**
 * Sends one prepared photo of [owner]'s import and yields each part of its page as it is read, from
 * [cursor] on where it was read in part, ending with the page, with why it was read no further, or
 * with how long the function, too [busy] to take it, asks to rest, in ms, or `otherUser` once the
 * browser is signed in as another. Aborted through [signal], it ends without a word.
 */
export async function* readPhoto(
  upload: File,
  owner: string,
  signal: AbortSignal,
  cursor: string | null = null,
): AsyncGenerator<PhotoPart | { failure: PhotoFailure } | { busy: number } | "otherUser"> {
  let resumed = cursor !== null;
  for await (const answer of answersTo("/api/photo-cards", upload, owner, signal, cursor)) {
    if ("lost" in answer) {
      yield { failure: { kind: answer.lost } };
      return;
    }
    if (isOtherUser(answer.status, answer.body)) {
      yield "otherUser";
      return;
    }
    // Refused before it was looked at, so it is not counted.
    if (answer.status === 503 && field(answer.body, "error") === "busy") {
      yield { busy: restOf(answer.retryAfter) };
      return;
    }
    const part =
      answer.status === 200
        ? (parsePart(answer.body, resumed) ?? { failure: { kind: "service" as const } })
        : { failure: failureOf(answer.status, answer.body) };
    yield part;
    if ("failure" in part || part.cursor === null) return;
    resumed = true;
  }
}

/**
 * The part a 200's [body] holds, null for one that holds none, as the phone's `parseExtraction`; a
 * [resumed] request may answer no card, the page ending where it left off.
 */
export function parsePart(body: unknown, resumed: boolean): PhotoPart | null {
  const cards = parseCandidates(body, resumed);
  if (!cards) return null;
  const set = field(body, "set_id");
  const next = field(body, "cursor");
  const partial = field(body, "partial") === true;
  const cursor = partial && typeof next === "string" && next !== "" ? next : null;
  return {
    cards,
    setId: typeof set === "string" && set ? set : null,
    unread: resumed ? null : parseUnread(field(body, "unread")),
    cut: field(body, "stopped") === true || (partial && cursor === null),
    cursor,
  };
}

/** What [status] and [body] mean; a 410, a cursor the function no longer takes, is `service`. */
function failureOf(status: unknown, body: unknown): PhotoFailure {
  if (status === 401) return { kind: "signIn" };
  if (status === 403 && field(body, "error") === "suspended") return { kind: "suspended" };
  if (status === 413 || status === 415) return { kind: "refused" };
  if (status === 422)
    return parseUnread(field(body, "unread")).length
      ? { kind: "noCards", unread: true }
      : { kind: "noCards" };
  if (status === 429) {
    const limit = field(body, "photo_limit");
    const period = field(body, "period");
    if (
      typeof limit === "number" &&
      Number.isInteger(limit) &&
      limit >= 0 &&
      (period === "day" || period === "month")
    )
      return { kind: "limit", limit, period };
  }
  if (status === 502) return { kind: "model" };
  // No AI configuration can read photos now (ADR 0162); the photo was not counted.
  if (status === 503 && field(body, "error") === "unavailable") return { kind: "unavailable" };
  return { kind: "service" };
}
