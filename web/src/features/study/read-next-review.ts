"use server";

import { nextReviewOf } from "./overview";
import { readToday } from "./read-today";

/**
 * When the next review falls due, as a sentence's words name its day: "내일", a weekday within a
 * week, or the date; null where no card waits for a later day or it cannot be read.
 */
export async function readNextReview(): Promise<string | null> {
  const read = await readToday();
  if ("failure" in read) return null;
  const { states, day, timeZone } = read.today;
  const stored = Object.values(states).flatMap((state) => (state ? [state] : []));
  const next = nextReviewOf(stored, day, timeZone);
  if (!next) return null;
  if (next.after === 1) return "내일";
  // Noon of the study day, which names its calendar date in any zone.
  return new Intl.DateTimeFormat("ko-KR", {
    timeZone,
    ...(next.after < 7 ? { weekday: "long" } : { month: "long", day: "numeric" }),
  }).format(next.start + 8 * 3_600_000);
}
