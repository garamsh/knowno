"use server";

import { type CardId, parseDeckId, readLibrary } from "@/features/decks";

import { nextReviewOf } from "./overview";
import { readToday } from "./read-today";

/**
 * When the next review falls due, of [note]'s cards where it is given, as a sentence's words name its day: "내일", a weekday within a
 * week, or the date; null where no card waits for a later day or it cannot be read.
 */
export async function readNextReview(note?: string): Promise<string | null> {
  const id = note === undefined ? null : parseDeckId(note);
  const [read, library] = await Promise.all([readToday(), id && readLibrary([id])]);
  if ("failure" in read || (library && "failure" in library)) return null;
  const { states, day, timeZone } = read.today;
  const ids = library ? library.library.cards.map((card) => card.id) : Object.keys(states);
  const stored = ids.flatMap((card) => states[card as CardId] ?? []);
  const next = nextReviewOf(stored, day, timeZone);
  if (!next) return null;
  if (next.after === 1) return "내일";
  // Noon of the study day, which names its calendar date in any zone.
  return new Intl.DateTimeFormat("ko-KR", {
    timeZone,
    ...(next.after < 7 ? { weekday: "long" } : { month: "long", day: "numeric" }),
  }).format(next.start + 8 * 3_600_000);
}
