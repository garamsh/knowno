import { ownGoalDays, usualCards } from "./daily-goal";
import { paceOf, type StudyDayTotal } from "./study-time";
import type { Model } from "./waiting-cards";

// The counts of exam mode (ADR 0372), as app/lib/study/src/exam_goal.dart counts them. Both are
// tested on supabase/fixtures/study-day/exam.json.

/** The fewest and most minutes a day suggested from the user's usual time. */
export const examLeastMinutes = 20;
export const examMostMinutes = 60;

/** The answers a new card takes until the exam, by the study days left, from simulation. */
const answersByDays = [
  [3, 1.36],
  [5, 1.67],
  [7, 2.0],
  [10, 2.6],
  [14, 2.8],
  [21, 3.2],
  [30, 3.5],
  [45, 4.2],
  [60, 4.7],
  [90, 5.4],
  [120, 5.8],
  [180, 6.7],
] as const;

const minute = 60_000;

/**
 * A reviewed card of the chosen decks as the study day started: how many study days until it is
 * due, below zero when overdue; and the study days from its last review to its due day.
 */
export type ExamCard = { dueIn: number; interval: number };

/** The cards of the chosen decks as the study day started. */
export type ExamCards = { unstarted: number; started: readonly ExamCard[] };

/** What an exam asks of the days until it. */
export type ExamPlan = {
  /** The study days from today to the day before the exam. */
  daysLeft: number;
  /**
   * The cards a day to show: what seeing every card takes on average, or, short of time, the most
   * suggested.
   */
  perDay: number;
  /** The whole minutes `perDay` cards take, rounded up. */
  minutes: number;
  /** The cards that can be seen by the exam. */
  covers: number;
  /** The cards of the chosen decks. */
  total: number;
  /** The cards a day it takes on average to see every card. */
  perDayForAll: number;
  /** Whether `perDayForAll` is past what is suggested. */
  shortOfTime: boolean;
};

/** The cards an exam gives a study day. */
export type ExamDay = { reviews: number; fresh: number };

/** The answers a new card takes with [daysLeft] study days left. */
export function examNewCardAnswers(daysLeft: number): number {
  let [before, answers]: readonly [number, number] = answersByDays[0];
  if (daysLeft <= before) return answers;
  for (const [days, next] of answersByDays.slice(1)) {
    if (daysLeft <= days) {
      return answers + ((next - answers) * (daysLeft - before)) / (days - before);
    }
    [before, answers] = [days, next];
  }
  return answers;
}

/** The answers a reviewed [card], due before the exam [daysLeft] days away, takes until it. */
function startedAnswers({ dueIn, interval }: ExamCard, daysLeft: number): number {
  const left = daysLeft - Math.max(dueIn, 0);
  return 1 + (1.1 * Math.log(1 + left / (Math.max(interval, 0) + 5))) / Math.LN2;
}

/**
 * The plan of an exam [daysLeft] study days away over [cards], for a user who studied [days], the
 * study days of the window, oldest first, scheduled by [model].
 */
export function examPlanOf(
  days: readonly StudyDayTotal[],
  { daysLeft, cards, model }: { daysLeft: number; cards: ExamCards; model: Model },
): ExamPlan {
  const pace = paceOf(days, model);
  const cardMs = Math.trunc((pace.reviewMs + pace.firstMs) / 2);
  const total = cards.unstarted + cards.started.length;
  const minutesOf = (count: number) => Math.ceil((count * cardMs) / minute);

  if (daysLeft <= 0) {
    const due = cards.started.filter((card) => card.dueIn <= 0).length;
    return {
      daysLeft: 0,
      perDay: due,
      minutes: minutesOf(due),
      covers: total,
      total,
      perDayForAll: due,
      shortOfTime: false,
    };
  }

  const suggested = suggestedCards(days, cardMs);
  const need = needPerDay(cards, daysLeft);
  const short = need > suggested;
  const perDayForAll = Math.ceil(need);
  const perDay = short ? suggested : perDayForAll;
  return {
    daysLeft,
    perDay,
    minutes: minutesOf(perDay),
    covers: short
      ? cards.started.length + startable(cards, 0.88 * suggested * daysLeft, daysLeft)
      : total,
    total,
    perDayForAll,
    shortOfTime: short,
  };
}

/**
 * The reviews of [cards] due in the study day [daysLeft] study days before an exam: on the last one,
 * those due on the exam's day too.
 */
export function examDueCount({ started }: ExamCards, daysLeft: number): number {
  const last = daysLeft === 1 ? 1 : 0;
  return started.filter((card) => card.dueIn <= last).length;
}

/**
 * The cards of the study day [daysLeft] study days before an exam last saved [savedDaysLeft] days
 * before it, over [cards], for a user who studied [days], and [savedDays] before the day it was
 * saved, scheduled by [model].
 */
export function examGoalOf(
  days: readonly StudyDayTotal[],
  {
    daysLeft,
    savedDaysLeft,
    savedDays,
    cards,
    model,
  }: {
    daysLeft: number;
    savedDaysLeft: number;
    savedDays: readonly StudyDayTotal[];
    cards: ExamCards;
    model: Model;
  },
): ExamDay {
  const due = examDueCount(cards, daysLeft);
  if (daysLeft <= 0) return { reviews: due, fresh: 0 };

  const suggestedBy = (studied: readonly StudyDayTotal[]) => {
    const pace = paceOf(studied, model);
    return suggestedCards(studied, Math.trunc((pace.reviewMs + pace.firstMs) / 2));
  };
  const need = needPerDay(cards, daysLeft);
  // Short of time, the day holds what the plan said as it was saved: the usual time grows as the
  // exam's days are studied, and would raise what is suggested with it.
  const said = suggestedBy(savedDays);
  const short = need > said;
  const ceiling = short ? said : Math.max(suggestedBy(days), Math.ceil(1.5 * need));

  let reviews = due;
  if (due > ceiling) {
    const overdue = cards.started.filter((card) => card.dueIn < 0).length;
    const over = Math.min(5, Math.ceil(daysLeft / 3));
    reviews = Math.min(due, Math.max(ceiling, due - overdue + Math.ceil(overdue / over)));
  }

  // The last days before the exam are for reviews alone.
  const reviewOnly =
    savedDaysLeft < 10
      ? Math.max(0, Math.min(1, savedDaysLeft - 1))
      : Math.min(28, Math.max(3, Math.round(savedDaysLeft / 5)));
  // Short of time, only the new cards there is time for are shared out, counted again each day
  // over the whole of what is suggested: `covers` says 0.88 of that, which is what is seen.
  const toStart = short ? startable(cards, said * daysLeft, daysLeft) : cards.unstarted;
  const share = daysLeft > reviewOnly ? Math.ceil(toStart / (daysLeft - reviewOnly)) : 0;
  return { reviews, fresh: Math.min(share, Math.max(0, ceiling - reviews)) };
}

/**
 * The cards a day suggested to a user of [days] whose card takes [cardMs]: twice the usual time,
 * kept from `examLeastMinutes` to `examMostMinutes`, or the usual time past that.
 */
function suggestedCards(days: readonly StudyDayTotal[], cardMs: number): number {
  const least = examLeastMinutes * minute;
  const most = examMostMinutes * minute;
  let time = least;
  if (days.length >= ownGoalDays) {
    const usual = (usualCards(days) ?? 0) * cardMs;
    time = usual > most ? usual : Math.min(most, Math.max(least, 2 * usual));
  }
  return Math.max(1, Math.trunc(time / cardMs));
}

/** The answers the started cards of [started] take in the [daysLeft] study days left. */
function answersOfStarted(started: readonly ExamCard[], daysLeft: number): number {
  const last = daysLeft === 1 ? 1 : 0;
  let answers = 0;
  for (const card of started) {
    if (card.dueIn < daysLeft + last) answers += startedAnswers(card, daysLeft);
  }
  return answers;
}

/** The answers a day it takes to see every card of [cards] in [daysLeft] study days. */
function needPerDay({ unstarted, started }: ExamCards, daysLeft: number): number {
  return (
    (unstarted * examNewCardAnswers(daysLeft) + answersOfStarted(started, daysLeft)) / daysLeft
  );
}

/**
 * The new cards of [cards] that [answers] answers in the [daysLeft] study days left have room to
 * start, beside those the started ones take.
 */
function startable({ unstarted, started }: ExamCards, answers: number, daysLeft: number): number {
  const room = answers - answersOfStarted(started, daysLeft);
  return Math.min(unstarted, Math.floor(Math.max(0, room) / examNewCardAnswers(daysLeft)));
}
