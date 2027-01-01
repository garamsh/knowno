import type { CardId } from "@/features/decks";

import { type CardStates, type SelectedQueue, selectQueue } from "./queue";
import { type DayAnswer, todayOf } from "./today-list";

// The order a session takes its cards in (ADR 0366), as app/lib/study/src/study_order.dart holds it.
// Both are tested on supabase/fixtures/study-day/order.json.

/**
 * The cards of [cards] a session takes first, for `orderQueue` to order: every one due before
 * [end], the study day's, then every new one, oldest first. None [answered] in the day is among
 * them: a card missed comes back at the time the engine sets.
 */
export function studyOrder<C extends { id: CardId; createdAt: number }>(
  cards: readonly C[],
  states: CardStates,
  { answered, end }: { answered: ReadonlySet<CardId>; end: number },
): SelectedQueue<C> {
  return selectQueue(
    cards.filter((card) => !answered.has(card.id)),
    states,
    { start: end, end, newCardsLeft: cards.length, extra: new Set(), waiting: new Set() },
  );
}

/**
 * The cards of [ordered], those of `studyOrder` once ordered, its last [fresh] the new ones, as a
 * session takes them: the reviews the day's goal still holds, [head.reviews], then the new cards it
 * still holds, [head.fresh], then the other reviews and the other new cards.
 */
export function goalOrder<C>(
  ordered: readonly C[],
  fresh: number,
  head: { reviews: number; fresh: number },
): C[] {
  const reviews = ordered.slice(0, ordered.length - fresh);
  const news = ordered.slice(ordered.length - fresh);
  return [
    ...reviews.slice(0, head.reviews),
    ...news.slice(0, head.fresh),
    ...reviews.slice(head.reviews),
    ...news.slice(head.fresh),
  ];
}

/**
 * `goalOrder` while an exam is on, over every deck (ADR 0376): of the notes [chosen] takes, the
 * reviews the day's goal still holds and the new cards it still holds, then their other reviews,
 * the other notes' reviews, their other new cards and the other notes' new cards.
 */
export function examOrder<C>(
  ordered: readonly C[],
  fresh: number,
  head: { reviews: number; fresh: number },
  chosen: (card: C) => boolean,
): C[] {
  const reviews = ordered.slice(0, ordered.length - fresh);
  const news = ordered.slice(ordered.length - fresh);
  const theirs = reviews.filter(chosen);
  const theirNew = news.filter(chosen);
  return [
    ...theirs.slice(0, head.reviews),
    ...theirNew.slice(0, head.fresh),
    ...theirs.slice(head.reviews),
    ...reviews.filter((card) => !chosen(card)),
    ...theirNew.slice(head.fresh),
    ...news.filter((card) => !chosen(card)),
  ];
}

/**
 * The cards of [cards] to study ahead once those of `studyOrder` are done: the least likely to be
 * recalled now first, a tie going to the lower card id. Only a card with a probability in [recalls]
 * and not [answered] in the day is taken, so a card just studied ahead does not come again.
 */
export function earlyOrder<C extends { id: CardId }>(
  cards: readonly C[],
  recalls: ReadonlyMap<CardId, number>,
  answered: ReadonlySet<CardId>,
): C[] {
  return cards
    .flatMap((card) => {
      const recall = recalls.get(card.id);
      return recall === undefined || answered.has(card.id) ? [] : [{ card, recall }];
    })
    .sort((a, b) => a.recall - b.recall || (a.card.id < b.card.id ? -1 : 1))
    .map(({ card }) => card);
}

/**
 * Those of [cards] that wait to be reviewed in [day]: due before it ends with no answer in it, or
 * answered "모른다" every time in it.
 */
export function dueCards(
  cards: Iterable<CardId>,
  states: CardStates,
  answers: readonly DayAnswer[],
  day: { start: number; end: number },
): Set<CardId> {
  return new Set(
    [...todayOf(cards, states, answers, day)].flatMap(([card, place]) =>
      place === "left" ? [card] : [],
    ),
  );
}

/** How many of [cards] wait to be reviewed in [day] (`dueCards`). */
export function dueCount(
  cards: Iterable<CardId>,
  states: CardStates,
  answers: readonly DayAnswer[],
  day: { start: number; end: number },
): number {
  return dueCards(cards, states, answers, day).size;
}

/** The cards of [cards] answered "모른다" every time in [day], which a session puts back. */
export function missedIn<C extends { id: CardId }>(
  cards: readonly C[],
  states: CardStates,
  answers: readonly DayAnswer[],
  day: { start: number; end: number },
): C[] {
  const ids = cards.map((card) => card.id);
  const places = todayOf(ids, states, answers, day);
  const answered = answeredIn(answers, day);
  return cards.filter((card) => answered.has(card.id) && places.get(card.id) === "left");
}

/** The ids of the cards answered in [day]. */
export const answeredIn = (
  answers: readonly DayAnswer[],
  day: { start: number; end: number },
): Set<CardId> =>
  new Set(
    answers
      .filter(({ reviewedAt }) => reviewedAt >= day.start && reviewedAt < day.end)
      .map(({ cardId }) => cardId),
  );
