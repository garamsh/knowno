import type { CardId } from "@/features/decks";

import { type CardState, type CardStates, type StudyDay, studyDayEnd } from "./queue";

// What the 오늘 page and the deck pages show of a selection beyond its queue, by the definitions
// of study.md, as app/lib/study/src/overview.dart computes them on the phone.

/** The interval, in days, from which a reviewed card counts as mastered (익힘). */
export const masteredIntervalDays = 21;

/** How many study days the next review looks ahead over, today included. */
export const chartDays = 7;

const day = 86_400_000;

/** How far a card has come: 익힘, 학습 중 or 새 카드. */
export type CardProgress = "mastered" | "learning" | "fresh";

/**
 * The progress of a card whose stored state is [state], undefined when it was never reviewed.
 * The current interval is the time from its last review to its due time.
 */
export function progressOf(state: CardState | undefined): CardProgress {
  if (!state) return "fresh";
  return state.due - state.lastReview >= masteredIntervalDays * day ? "mastered" : "learning";
}

/** The least of a cover that is painted once a card was studied, and the most before every card is mastered. */
export const leastPainted = 0.08;
export const mostPainted = 0.92;

/**
 * How far a card whose stored state is [state] has come to 익힘, from 0 to 1: its current interval,
 * as `progressOf` reads it, of the one that counts as mastered.
 */
function masteredShare(state: CardState | undefined): number {
  if (!state) return 0;
  return Math.min(1, Math.max(0, (state.due - state.lastReview) / (masteredIntervalDays * day)));
}

/**
 * How many of a selection's cards are mastered, learning and new, and how much of the note's cover
 * is `painted`, from 0 to 1: the mean of how far each card has come to mastered, none for no card
 * studied, all for every card mastered, and else between the least and the most (ADR 0325).
 */
export type DeckProgress = { mastered: number; learning: number; fresh: number; painted: number };

/** The progress of every one of [cards], from the stored [states] of those reviewed. */
export function deckProgress(cards: Iterable<{ id: CardId }>, states: CardStates): DeckProgress {
  const progress = { mastered: 0, learning: 0, fresh: 0 };
  let shares = 0;
  for (const card of cards) {
    const state = states[card.id];
    progress[progressOf(state)] += 1;
    shares += masteredShare(state);
  }
  const total = progress.mastered + progress.learning + progress.fresh;
  if (progress.fresh === total) return { ...progress, painted: 0 };
  if (progress.mastered === total) return { ...progress, painted: 1 };
  return { ...progress, painted: Math.min(mostPainted, Math.max(leastPainted, shares / total)) };
}

/**
 * The first study day after [today], within `chartDays` of it, on which one of the stored
 * [states] falls due in [timeZone]: how many days after [today] it is, and how many cards that day
 * takes of those that fall due in it, [reviews] at most (`dailyReviews`); null when none does.
 */
export function nextReviewOf(
  states: Iterable<CardState>,
  today: StudyDay,
  timeZone: string,
  reviews: number,
): { after: number; cards: number } | null {
  const ends = [today.end];
  while (ends.length < chartDays) {
    ends.push(studyDayEnd(ends[ends.length - 1] ?? today.end, timeZone));
  }
  const counts = Array.from({ length: chartDays }, () => 0);
  for (const state of states) {
    // A card due before the day ends, today's or overdue, is on no later day.
    const index = ends.findIndex((end) => state.due < end);
    if (index > 0) counts[index] = (counts[index] ?? 0) + 1;
  }
  const after = counts.findIndex((count, index) => index > 0 && count > 0);
  return after > 0 ? { after, cards: Math.min(counts[after] ?? 0, reviews) } : null;
}
