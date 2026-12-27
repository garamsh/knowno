import type { CardId } from "@/features/decks";

import type { CardProgress } from "./overview";
import { studyDayStart } from "./queue";
import { calendarDate, fadingRecall } from "./stats";

// What the 분석 page shows, as app/lib/study/src/analysis.dart computes it on the phone; both are
// tested on supabase/fixtures/study-day/analysis.json.

/** How many study days, today's included, a stuck note's reviews are read over. */
export const stuckDays = 30;

/** The fewest scheduled reviews in `stuckDays` a note is judged on. */
export const stuckReviews = 30;

/** How many notes `Analysis.stuck` holds at most. */
export const stuckNotesShown = 3;

/** The fewest study days a card was not known on review that make it one often missed. */
export const wrongDays = 3;

/** How many days after today `Analysis.upcoming` covers. */
export const upcomingDays = 7;

/** The longest one answer counts toward the study time, in milliseconds. */
export const answerTimeCapMs = 30_000;

const day = 86_400_000;

/** A live card: its note, how far it has come, and, once reviewed, its recall now and due time. */
export type AnalysisCard = {
  id: CardId;
  deckId: string;
  progress: CardProgress;
  recall?: number;
  due?: number;
};

/** A stored answer, when it was given and how long its card was on screen, in milliseconds. */
export type AnalysisAnswer = {
  cardId: CardId;
  know: boolean;
  reviewedAt: number;
  durationMs: number;
};

/** A note whose scheduled reviews of the last `stuckDays` were known less than 90% of the time. */
export type StuckNote = { deckId: string; reviews: number; known: number };

/** A card not known on review on `days` study days, the latest at `last`. */
export type WrongCard = { cardId: CardId; days: number; last: number };

/** A calendar date, at midnight UTC, and the reviewed cards due on its study day. */
export type UpcomingDay = { date: number; cards: number };

/** The distinct cards answered on a study day and the time its answers took. */
export type DayStudy = { cards: number; timeMs: number };

/** The note most often missed, the day ahead with many more cards than the others, or both. */
export type Suggestion = { stuck: string | null; busy: number | null };

/** What the 분석 page shows; its dates are calendar dates at midnight UTC. */
export type Analysis = {
  stuck: StuckNote[];
  /** Whether any note holds `stuckReviews` reviews, so an empty `stuck` means none is stuck. */
  judged: boolean;
  wrong: WrongCard[];
  remembered: number;
  reviewed: number;
  mastered: number;
  learning: number;
  fresh: number;
  fading: number;
  upcoming: UpcomingDay[];
  studied: Map<number, DayStudy>;
  weekTimeMs: number;
  /** Null where the week before holds no answer. */
  lastWeekTimeMs: number | null;
  firstAnswer: number | null;
  firstWeek: boolean;
  suggestion: Suggestion | null;
};

/**
 * The `Analysis` at `now` in `timeZone`. `cards` are the live ones; `answers` every stored one, a
 * card no longer live counting toward the study days and time alone.
 */
export function analyse(
  cards: readonly AnalysisCard[],
  answers: readonly AnalysisAnswer[],
  now: number,
  timeZone: string,
): Analysis {
  const dateOf = (instant: number) => calendarDate(studyDayStart(instant, timeZone), timeZone);
  const live = new Map(cards.map((card) => [card.id, card]));
  const today = dateOf(now);
  const windowStart = today - (stuckDays - 1) * day;
  const monday = today - ((new Date(today).getUTCDay() + 6) % 7) * day;

  const ordered = [...answers].sort((a, b) => a.reviewedAt - b.reviewedAt);
  const lastDay = new Map<CardId, number>();
  const dayCards = new Map<number, Set<CardId>>();
  const dayTime = new Map<number, number>();
  const notes = new Map<string, StuckNote>();
  const missed = new Map<CardId, WrongCard>();
  for (const answer of ordered) {
    const date = dateOf(answer.reviewedAt);
    const time = Math.min(answer.durationMs, answerTimeCapMs);
    dayCards.set(date, (dayCards.get(date) ?? new Set()).add(answer.cardId));
    dayTime.set(date, (dayTime.get(date) ?? 0) + time);
    const previous = lastDay.get(answer.cardId);
    lastDay.set(answer.cardId, date);
    const card = live.get(answer.cardId);
    // A scheduled review: the card's first answer of a day after its first.
    if (!card || previous === undefined || previous >= date) continue;
    if (date >= windowStart) {
      const note = notes.get(card.deckId) ?? { deckId: card.deckId, reviews: 0, known: 0 };
      note.reviews += 1;
      if (answer.know) note.known += 1;
      notes.set(card.deckId, note);
    }
    if (!answer.know) {
      const days = (missed.get(card.id)?.days ?? 0) + 1;
      missed.set(card.id, { cardId: card.id, days, last: answer.reviewedAt });
    }
  }

  const stuck = [...notes.values()]
    .filter((note) => note.reviews >= stuckReviews && note.known * 10 < note.reviews * 9)
    // known / reviews compared without a division.
    .sort(
      (a, b) =>
        a.known * b.reviews - b.known * a.reviews ||
        b.reviews - a.reviews ||
        compare(a.deckId, b.deckId),
    )
    .slice(0, stuckNotesShown);
  const wrong = [...missed.values()]
    .filter((card) => card.days >= wrongDays)
    .sort((a, b) => b.days - a.days || b.last - a.last || compare(a.cardId, b.cardId));

  let recall = 0;
  let reviewed = 0;
  let fading = 0;
  const progress = { mastered: 0, learning: 0, fresh: 0 };
  const due = new Map<number, number>();
  for (const card of live.values()) {
    progress[card.progress] += 1;
    if (card.recall !== undefined) {
      recall += card.recall;
      reviewed += 1;
      if (card.recall < fadingRecall) fading += 1;
    }
    if (card.due !== undefined) {
      const date = dateOf(card.due);
      due.set(date, (due.get(date) ?? 0) + 1);
    }
  }
  const upcoming = Array.from({ length: upcomingDays }, (_, index) => {
    const date = today + (index + 1) * day;
    return { date, cards: due.get(date) ?? 0 };
  });

  const timeFrom = (start: number) => {
    const times = Array.from({ length: 7 }, (_, index) => dayTime.get(start + index * day));
    return times.every((time) => time === undefined)
      ? null
      : times.reduce<number>((sum, time) => sum + (time ?? 0), 0);
  };

  const firstAnswer = ordered[0] ? dateOf(ordered[0].reviewedAt) : null;
  const note = stuck[0]?.deckId ?? null;
  const busy = busyDay(upcoming);
  return {
    stuck,
    judged: [...notes.values()].some((entry) => entry.reviews >= stuckReviews),
    wrong,
    remembered: Math.round(recall),
    reviewed,
    ...progress,
    fading,
    upcoming,
    studied: new Map(
      [...dayCards].map(([date, seen]) => [
        date,
        { cards: seen.size, timeMs: dayTime.get(date) ?? 0 },
      ]),
    ),
    weekTimeMs: timeFrom(monday) ?? 0,
    lastWeekTimeMs: timeFrom(monday - 7 * day),
    firstAnswer,
    firstWeek: firstAnswer !== null && today - firstAnswer < 7 * day,
    suggestion: note === null && busy === null ? null : { stuck: note, busy },
  };
}

/** The first day holding half again the average and over ten cards more than it, or null. */
function busyDay(upcoming: readonly UpcomingDay[]): number | null {
  let total = 0;
  let most: UpcomingDay | undefined;
  for (const entry of upcoming) {
    total += entry.cards;
    if (!most || entry.cards > most.cards) most = entry;
  }
  const average = total / upcoming.length;
  return most && most.cards >= average * 1.5 && most.cards - average > 10 ? most.date : null;
}

function compare(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}
