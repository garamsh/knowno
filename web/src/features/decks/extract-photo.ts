import { loadMarkupEngine } from "@/design/markup-engine";
import { downscalePhoto } from "@/design/prepare-photo";
import { readEvents } from "@/supabase/event-stream";
import { field } from "@/supabase/row";

import { type Candidate, parseCandidates } from "./photo-candidates";
import type { PhotoFailure } from "./photo-failure";
import { parseUnread, type UnreadPlace } from "./unread-place";

/** What one part of a photo's page gave, and whether the page goes on after it. */
export type PhotoPart = {
  cards: Candidate[];
  /** The set the function made of the photo's cards, which refining them names; null for none. */
  setId: string | null;
  /** What could not be read; null after a photo's first part, which alone says. */
  unread: UnreadPlace[] | null;
  /** Whether the page held more cards than were made, which reading it again does not change. */
  cut: boolean;
  more: boolean;
};

/**
 * Prepares any chosen photo as the phone's `downscalePhoto` does (`@/design/prepare-photo`); a
 * file the browser cannot decode is `unreadable`, one too large even at the lowest quality
 * `refused`.
 */
export async function preparePhoto(file: Blob): Promise<File | PhotoFailure> {
  const prepared = await downscalePhoto(file);
  return typeof prepared === "string" ? { kind: prepared } : prepared;
}

/**
 * Sends one prepared photo and yields each part of its page as it is read, ending with the page or
 * with why it was read no further. Aborted through [signal], it ends without a word.
 */
export async function* readPhoto(
  upload: File,
  signal: AbortSignal,
): AsyncGenerator<PhotoPart | { failure: PhotoFailure }> {
  let resumed = false;
  try {
    // The cards' text is read by the engine, which the browser loads as the page opens.
    await loadMarkupEngine();
    const response = await fetch("/api/photo-cards", {
      method: "POST",
      headers: { "Content-Type": upload.type },
      body: upload,
      signal,
    });
    if (response.status !== 200 || !response.body) {
      const body: unknown = await response.json().catch(() => null);
      yield { failure: failureOf(response.status, body) };
      return;
    }
    for await (const event of readEvents(response.body)) {
      if (event.name !== "answer") continue;
      const answer: unknown = JSON.parse(event.data);
      const part = parsePart(field(answer, "status"), field(answer, "body"), resumed);
      yield part;
      if ("failure" in part || !part.more) return;
      resumed = true;
    }
  } catch (cause) {
    if (signal.aborted) return;
    if (cause instanceof SyntaxError) {
      yield { failure: { kind: "service" } };
      return;
    }
  }
  // The connection ended before the page did.
  if (!signal.aborted) yield { failure: { kind: "offline" } };
}

/**
 * The part a 200 holds, or the failure a status means, as the phone's `parseExtraction`; a
 * [resumed] request may answer no card, the page ending where it left off.
 */
function parsePart(
  status: unknown,
  body: unknown,
  resumed: boolean,
): PhotoPart | { failure: PhotoFailure } {
  if (status !== 200) return { failure: failureOf(status, body) };
  const cards = parseCandidates(body, resumed);
  if (!cards) return { failure: { kind: "service" } };
  const set = field(body, "set_id");
  const cursor = field(body, "cursor");
  const partial = field(body, "partial") === true;
  const more = partial && typeof cursor === "string" && cursor !== "";
  return {
    cards,
    setId: typeof set === "string" && set ? set : null,
    unread: resumed ? null : parseUnread(field(body, "unread")),
    cut: field(body, "stopped") === true || (partial && !more),
    more,
  };
}

/** What [status] and [body] mean; a 410, a cursor the function no longer takes, is `service`. */
function failureOf(status: unknown, body: unknown): PhotoFailure {
  if (status === 401) return { kind: "signIn" };
  if (status === 403 && field(body, "error") === "suspended") return { kind: "suspended" };
  if (status === 413 || status === 415) return { kind: "refused" };
  if (status === 422) return { kind: "noCards" };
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
