import type { CardId } from "@/features/decks";

import { recallAt, toSeconds } from "./engine-server";
import type { CardState, CardStates } from "./queue";
import type { ExamOrder } from "./exam-today";
import { answeredIn, earlyOrder, missedIn, studyOrder } from "./study-order";
import type { DayAnswer } from "./today-list";

/** How many cards a study page is sent at a time. */
export const cardsPerPage = 100;

type Studyable = { id: CardId; createdAt: number };

/**
 * A card's recall at [now], which orders the cards studied early. FSRS-6 reads a card's recall
 * from the share of its interval that has passed alone, so that share orders its cards without
 * their memory.
 */
function recallOf({ fsrs7, lastReview, due }: CardState, now: number): number {
  if (fsrs7) {
    const recalled = recallAt({ model: "fsrs7", ...fsrs7, lastReview: toSeconds(lastReview) }, now);
    if ("recall" in recalled) return recalled.recall;
  }
  return 0.9 ** ((now - lastReview) / Math.max(1, due - lastReview));
}

/**
 * The next `cardsPerPage` cards to study of [cards] that the page does not already hold, [held]:
 * the due ones, then the new ones, then those studied early, with the counts left unsent. The first
 * [share] new ones, which the day's goal still holds (`goalOrder`), are on the page whatever the due
 * ones before them. While an [exam] orders the session, its notes' cards come first in each, and
 * count as due until its time (`examOrder`). The engine must be loaded.
 */
export function upcomingPage<C extends Studyable & { deckId?: string }>(
  cards: readonly C[],
  states: CardStates,
  day: { start: number; end: number },
  answers: readonly DayAnswer[],
  now: number,
  held: ReadonlySet<string> = new Set(),
  share = 0,
  exam: ExamOrder | null = null,
) {
  const answered = answeredIn(answers, day);
  const chosen = ({ deckId }: C) => deckId !== undefined && !!exam?.deckIds.includes(deckId);
  // A card the exam takes before it is due is queued as one due as the day ends.
  let ordering = states;
  if (exam && exam.dueBy > day.end) {
    ordering = { ...states };
    for (const card of cards.filter(chosen)) {
      const state = states[card.id];
      if (state && state.due >= day.end && state.due < exam.dueBy) {
        ordering[card.id] = { ...state, due: day.end - 1 };
      }
    }
  }
  const selected = studyOrder(cards, ordering, { answered, end: day.end });
  const { backlog } = selected;
  const theirsFirst = (list: C[]) =>
    exam ? [...list.filter(chosen), ...list.filter((card) => !chosen(card))] : list;
  const dueCount = selected.cards.length - selected.fresh;
  const due = theirsFirst(selected.cards.slice(0, dueCount));
  const fresh = theirsFirst(selected.cards.slice(dueCount));
  const recalls = new Map<CardId, number>();
  for (const { id } of cards) {
    const state = ordering[id];
    if (state && state.due >= day.end) recalls.set(id, recallOf(state, now));
  }
  const early = earlyOrder(cards, recalls, answered);
  const missed = missedIn(cards, states, answers, day);
  let room = cardsPerPage;
  let unsent = 0;
  const take = (list: C[]) => {
    const left = list.filter((card) => !held.has(card.id));
    const taken = left.slice(0, room);
    room -= taken.length;
    unsent += left.length - taken.length;
    return taken;
  };
  const first = take(fresh.slice(0, share));
  const sent = {
    due: take(due),
    fresh: [...first, ...take(fresh.slice(share))],
    early: take(early),
  };
  const unsentDue = due.filter((card) => !held.has(card.id)).length - sent.due.length;
  return { ...sent, missed, backlog, unsent, unsentDue };
}

/** The stored [states] of the cards of [list], which names each by its id or as its card's. */
export function statesOf(
  states: CardStates,
  list: readonly ({ id: CardId } | { cardId: CardId })[],
): CardStates {
  const own: CardStates = {};
  for (const item of list) {
    const id = "cardId" in item ? item.cardId : item.id;
    const state = states[id];
    if (state) own[id] = state;
  }
  return own;
}
