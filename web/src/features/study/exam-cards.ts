import type { CardId } from "@/features/decks";

import type { ExamCard, ExamCards } from "./exam-goal";
import { type CardStates, studyDates } from "./queue";
import type { GivenAnswer } from "./waiting-cards";

// The chosen notes' cards as an exam counts them (ADR 0372), as app/lib/study/src/exam_cards.dart
// reads them.

const dayMs = 86_400_000;

/** The study days from the study day starting at [start] in [timeZone] to [date], `2027-01-31`. */
export function examDaysLeft(date: string, start: number, timeZone: string): number {
  return Math.round((Date.parse(date) - studyDates(timeZone)(start)) / dayMs);
}

/**
 * The live cards [cardIds] as the study day starting at [start] in [timeZone] started: by [states],
 * each reviewed card's stored state, and [history], every answer to each card answered in the day,
 * oldest first. Answering during the day does not change them: a card answered in it that had an
 * answer before is due today, and one that had none is not started.
 */
export function examCardsOf(
  cardIds: Iterable<CardId>,
  {
    states,
    history,
    start,
    timeZone,
  }: {
    states: CardStates;
    history: Partial<Record<CardId, readonly GivenAnswer[]>>;
    start: number;
    timeZone: string;
  },
): ExamCards {
  const dateOf = studyDates(timeZone);
  const today = dateOf(start);
  const days = (from: number, to: number) => Math.round((to - from) / dayMs);
  let unstarted = 0;
  const started: ExamCard[] = [];
  for (const id of cardIds) {
    const answers = history[id];
    const before = answers?.findLast(({ at }) => at < start);
    const state = states[id];
    if (before) {
      started.push({ dueIn: 0, interval: days(dateOf(before.at), today) });
    } else if (state && !answers) {
      const due = dateOf(state.due);
      started.push({ dueIn: days(today, due), interval: days(dateOf(state.lastReview), due) });
    } else {
      unstarted += 1;
    }
  }
  return { unstarted, started };
}
