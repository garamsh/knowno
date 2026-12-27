import type { CardId } from "@/features/decks";

import { studyDayEnd, studyDayStart } from "./queue";

// The study days and the streaks, as app/lib/study/src/stats.dart computes them on the phone. The server's study_record_days groups the answers by study day as
// [recordDays] does (ADR 0047).

/** One study day with an answer: its start, the distinct cards answered, its scheduled reviews and those known. */
export type RecordDay = { dayStart: number; cards: number; reviews: number; known: number };

/** A stored answer, as [recordDays] reads it. */
export type RecordAnswer = { cardId: CardId; know: boolean; reviewedAt: number };

/**
 * Each study day in [timeZone] holding one of [answers], oldest first. A review is scheduled when
 * it is a card's first answer of its study day and the card has an answer on an earlier one: a
 * card's first answer ever, and a re-show after "모른다" on the same day, are left out.
 */
export function recordDays(answers: Iterable<RecordAnswer>, timeZone: string): RecordDay[] {
  const ordered = [...answers].sort((a, b) => a.reviewedAt - b.reviewedAt);
  const lastDay = new Map<CardId, number>();
  const days = new Map<number, { cards: Set<CardId>; reviews: number; known: number }>();
  for (const answer of ordered) {
    const dayStart = studyDayStart(answer.reviewedAt, timeZone);
    const day = days.get(dayStart) ?? { cards: new Set<CardId>(), reviews: 0, known: 0 };
    days.set(dayStart, day);
    day.cards.add(answer.cardId);
    const previous = lastDay.get(answer.cardId);
    lastDay.set(answer.cardId, dayStart);
    if (previous === undefined || previous >= dayStart) continue;
    day.reviews += 1;
    if (answer.know) day.known += 1;
  }
  return [...days.entries()]
    .sort(([a], [b]) => a - b)
    .map(([dayStart, day]) => ({
      dayStart,
      cards: day.cards.size,
      reviews: day.reviews,
      known: day.known,
    }));
}

/** The probability of recall below which a card is about to be forgotten (곧 잊을 카드). */
export const fadingRecall = 0.8;

/** How many study days the heatmap covers: twelve weeks. */
export const heatmapDays = 84;

/** The cards answered on a study day, and the calendar date it starts on, at midnight UTC. */
export type StudyDayCount = { date: number; cards: number };

/**
 * The distinct cards answered on each of the last [heatmapDays] study days, oldest first, the
 * last being today's, in [timeZone], from [days].
 */
export function studyDayCounts(
  days: readonly RecordDay[],
  now: number,
  timeZone: string,
): StudyDayCount[] {
  const cards = new Map(days.map((day) => [day.dayStart, day.cards]));
  const starts = [studyDayStart(now, timeZone)];
  while (starts.length < heatmapDays) {
    starts.push(dayBefore(starts[starts.length - 1] ?? now, timeZone));
  }
  return starts.reverse().map((start) => ({
    date: calendarDate(start, timeZone),
    cards: cards.get(start) ?? 0,
  }));
}

/** How many levels a heatmap cell is drawn at, a day without a card included. */
export const heatLevels = 4;

/**
 * The level a study day with [cards] is drawn at when the busiest day of the heatmap holds
 * [most]: 0 without a card, then 1 to 3 by which third of 1 to [most] it falls in.
 */
export function heatLevel(cards: number, most: number): number {
  if (cards <= 0) return 0;
  return Math.min(heatLevels - 1, Math.max(1, Math.ceil((3 * cards) / most)));
}

/** The most study days in a row in [timeZone] that hold one of [answers]. */
export function bestStreak(answers: Iterable<number>, timeZone: string): number {
  const days = [...new Set([...answers].map((at) => studyDayStart(at, timeZone)))].sort(
    (a, b) => a - b,
  );
  let best = 0;
  let run = 0;
  let previous: number | null = null;
  for (const start of days) {
    run = previous !== null && studyDayEnd(previous, timeZone) === start ? run + 1 : 1;
    best = Math.max(best, run);
    previous = start;
  }
  return best;
}

/** The start of the study day before the one starting at [start] in [timeZone]. */
function dayBefore(start: number, timeZone: string): number {
  return studyDayStart(start - 1000, timeZone);
}

/** The calendar date, at midnight UTC, that the study day starting at [start] starts on in [timeZone]. */
export function calendarDate(start: number, timeZone: string): number {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(start);
  const part = (type: Intl.DateTimeFormatPartTypes) =>
    Number(parts.find((entry) => entry.type === type)?.value);
  return Date.UTC(part("year"), part("month") - 1, part("day"));
}
