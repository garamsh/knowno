import type { CardId, DeckId } from "@/features/decks";

import { type DailyGoal, ownGoalDays } from "./daily-goal";
import { examCardsOf } from "./exam-cards";
import { examDueCount, examGoalOf } from "./exam-goal";
import { type CardStates, paceMinimum, studyDayEnd } from "./queue";
import { paceOf, sessionMinutes, type StudyDayTotal } from "./study-time";
import type { GivenAnswer, Model } from "./waiting-cards";

// A study day while an exam is on (ADR 0376), counted apart from the ordinary goal of
// daily-goal.ts, as app/lib/study/src/exam_today.dart counts it.

/**
 * The exam that is on as a study day counts it: its notes; the study days left to its day, and
 * those left as it was saved; and the study days of the window before the day it was saved.
 */
export type ExamToday = {
  deckIds: DeckId[];
  daysLeft: number;
  savedDaysLeft: number;
  savedDays: readonly StudyDayTotal[];
};

/**
 * What an exam makes of the day that starts at [start]: its goal over the live cards [chosen] of
 * the exam's notes, the reviews of theirs due, and the reviews and new cards of theirs the goal
 * still holds. A goal [kept] for the day already stands, for [most] cards at the most, those the
 * day has over every note.
 */
export function examDayOf(
  exam: ExamToday,
  {
    chosen,
    states,
    history,
    start,
    timeZone,
    days,
    model,
    kept,
    most,
  }: {
    chosen: readonly CardId[];
    states: CardStates;
    history: Partial<Record<CardId, readonly GivenAnswer[]>>;
    start: number;
    timeZone: string;
    days: readonly StudyDayTotal[];
    model: Model;
    kept?: number;
    most: number;
  },
): DailyGoal & { due: number; head: { reviews: number; fresh: number } } {
  const cards = examCardsOf(chosen, { states, history, start, timeZone });
  const { daysLeft, savedDaysLeft, savedDays } = exam;
  const day = examGoalOf(days, { daysLeft, savedDaysLeft, savedDays, cards, model });
  const due = examDueCount(cards, daysLeft);
  const goal = kept === undefined ? day.reviews + day.fresh : Math.min(kept, most);
  // A goal past the reviews of the day's is filled with new cards, as far as there are any.
  const reviews = Math.max(Math.min(goal, day.reviews), goal - cards.unstarted);
  const { reviewed, started } = answeredOf(chosen, history, start);
  const answers = days.reduce((sum, total) => sum + total.reviews + total.firstAnswers, 0);
  return {
    cards: goal,
    reviews,
    minutes:
      days.length >= ownGoalDays && answers < paceMinimum
        ? null
        : sessionMinutes(reviews, goal - reviews, paceOf(days, model)),
    reviewsDue: due > 0,
    due,
    head: {
      reviews: Math.max(0, reviews - reviewed),
      fresh: Math.max(0, goal - reviews - started),
    },
  };
}

/**
 * The cards of [cards] answered in the day that starts at [start], by [history], the answers to
 * each card answered in it: those with an answer before it, and those without.
 */
export function answeredOf(
  cards: readonly CardId[],
  history: Partial<Record<CardId, readonly GivenAnswer[]>>,
  start: number,
): { reviewed: number; started: number } {
  const counts = { reviewed: 0, started: 0 };
  for (const card of cards) {
    const answers = history[card];
    if (!answers?.some(({ at }) => at >= start)) continue;
    if (answers.some(({ at }) => at < start)) counts.reviewed += 1;
    else counts.started += 1;
  }
  return counts;
}

/**
 * How an exam orders a session over every deck: its notes, and until when their cards count as
 * due: the day's end, or on the last study day the end of the exam's day.
 */
export type ExamOrder = { deckIds: readonly string[]; dueBy: number };

/** The [ExamOrder] of [exam] in the day that ends at [end] in [timeZone]. */
export function examOrderOf(exam: ExamToday, end: number, timeZone: string): ExamOrder {
  return {
    deckIds: exam.deckIds,
    dueBy: exam.daysLeft === 1 ? studyDayEnd(end, timeZone) : end,
  };
}
