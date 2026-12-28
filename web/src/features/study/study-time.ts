import type { CardId } from "@/features/decks";

import type { Answer } from "./answer-write";
import {
  answerCapMs,
  dayCeilingPercent,
  defaultAnswerMs,
  defaultNewMissPercent,
  defaultReviewMissPercent,
  knownRecallPercent,
  missedRecallPercent,
  paceHalfLife,
  paceMinimum,
  reviewAverageDays,
  reviewsPerNewCard,
} from "./queue";
import type { Model } from "./waiting-cards";

// The day's new cards from the user's daily study minutes and pace, by the rules of study.md, as
// app/lib/study/src/study_time.dart computes them.

/**
 * One study day's answers, each counted up to `answerCapMs`: the time and number of the answers
 * that were not their card's first, and of those that were; the number of the day's review cards,
 * those with an answer before the day; and how many of those that were first, and of the review
 * cards' first answers of the day, were "모른다", null from a server that does not count them. A
 * card first answered in the day is a new card, whose later answers in it are reviews too.
 */
export type StudyDayTotal = {
  reviewMs: number;
  reviews: number;
  firstMs: number;
  firstAnswers: number;
  reviewCards: number;
  firstMisses: number | null;
  reviewMisses: number | null;
};

/**
 * How long one card is expected to take the user in a study day, every answer to it counted, in
 * whole milliseconds: a review card, and a new card on its first day.
 */
export type Pace = { reviewMs: number; firstMs: number };

/** One of a study day's answers, as its total counts them. */
type CountedAnswer = { cardId: CardId; answer: Answer; durationMs: number };

/**
 * The total of [answers], those of one study day, oldest first, [reviewed] being the cards with an
 * answer before it, as the server's `study_days_before` counts them.
 */
export function totalOf(
  answers: readonly CountedAnswer[],
  reviewed: ReadonlySet<CardId>,
): StudyDayTotal {
  const total = {
    reviewMs: 0,
    reviews: 0,
    firstMs: 0,
    firstAnswers: 0,
    reviewCards: 0,
    firstMisses: 0,
    reviewMisses: 0,
  };
  const seen = new Set<CardId>();
  for (const { cardId, answer, durationMs } of answers) {
    const missed = answer === "dontKnow" ? 1 : 0;
    const firstOfDay = !seen.has(cardId);
    seen.add(cardId);
    if (firstOfDay && !reviewed.has(cardId)) {
      total.firstMs += cappedMs(durationMs);
      total.firstAnswers += 1;
      total.firstMisses += missed;
      continue;
    }
    total.reviewMs += cappedMs(durationMs);
    total.reviews += 1;
    if (firstOfDay) {
      total.reviewCards += 1;
      total.reviewMisses += missed;
    }
  }
  return total;
}

/** An answer's time as the day's study time and the pace count it, up to `answerCapMs`. */
export function cappedMs(durationMs: number): number {
  return Math.min(durationMs, answerCapMs);
}

/**
 * The mean of a kind over [days], the study days of the window, oldest first: the sum of [sum] over
 * the sum of [n], each day weighted 0.5^(age / `paceHalfLife`); and the count of the kind,
 * unweighted. A day whose [sum] is unknown is left out. The mean is 0 with none.
 */
function weighted(
  days: readonly StudyDayTotal[],
  sum: (day: StudyDayTotal) => number | null,
  n: (day: StudyDayTotal) => number,
): { mean: number; count: number } {
  let total = 0;
  let number = 0;
  let count = 0;
  days.forEach((day, index) => {
    const of = sum(day);
    if (of === null) return;
    const weight = 0.5 ** ((days.length - 1 - index) / paceHalfLife);
    total += weight * of;
    number += weight * n(day);
    count += n(day);
  });
  return { mean: count === 0 ? 0 : total / number, count };
}

/**
 * The user's own mean of a kind, as `weighted` takes it, with [unknown] counted as `paceMinimum`
 * more of the kind.
 */
function own(
  days: readonly StudyDayTotal[],
  sum: (day: StudyDayTotal) => number | null,
  n: (day: StudyDayTotal) => number,
  unknown: number,
): number {
  const { mean, count } = weighted(days, sum, n);
  return (mean * count + unknown * paceMinimum) / (count + paceMinimum);
}

/**
 * The time of one answer of a kind by ADR 0085, in whole milliseconds, at least one, or
 * `defaultAnswerMs` with fewer than `paceMinimum`.
 */
function answerMs(
  days: readonly StudyDayTotal[],
  ms: (day: StudyDayTotal) => number,
  n: (day: StudyDayTotal) => number,
): number {
  const { mean, count } = weighted(days, ms, n);
  return count < paceMinimum ? defaultAnswerMs : Math.max(1, Math.round(mean));
}

/**
 * How the user answers, from their own answers and the defaults they start at (ADR 0335): the time
 * of a card's first answer and of any later one, in milliseconds, and the shares of new cards
 * missed at their first answer and of review cards at their first of a day.
 */
export type Habits = {
  firstMs: number;
  laterMs: number;
  newMisses: number;
  reviewMisses: number;
};

/** The user's `Habits` after [days], the study days of the window, oldest first. */
export function habitsOf(days: readonly StudyDayTotal[]): Habits {
  return {
    firstMs: own(
      days,
      (day) => day.firstMs,
      (day) => day.firstAnswers,
      defaultAnswerMs,
    ),
    laterMs: own(
      days,
      (day) => day.reviewMs,
      (day) => day.reviews,
      defaultAnswerMs,
    ),
    newMisses: own(
      days,
      (day) => day.firstMisses,
      (day) => day.firstAnswers,
      defaultNewMissPercent / 100,
    ),
    reviewMisses: own(
      days,
      (day) => day.reviewMisses,
      (day) => day.reviewCards,
      defaultReviewMissPercent / 100,
    ),
  };
}

/**
 * The user's pace after [days], the study days of the window, oldest first, scheduled by [model]:
 * the answers a card of each kind is expected to take in a day, by how often the user misses the
 * kind's first and how the day shows a card again (ADR 0329), at the time the user's own answers
 * take (ADR 0335).
 */
export function paceOf(days: readonly StudyDayTotal[], model: Model): Pace {
  const { firstMs, laterMs, newMisses, reviewMisses } = habitsOf(days);
  // A missed card is shown until it is known.
  const untilKnown = 100 / missedRecallPercent;
  // Under FSRS-7 a new card missed first comes once more within the day after that, and is shown
  // until it is known again when it is missed then.
  const onceMore = model === "fsrs7" ? 1 + ((100 - knownRecallPercent) / 100) * untilKnown : 0;
  return {
    reviewMs: Math.round(laterMs * (1 + reviewMisses * untilKnown)),
    firstMs: Math.round(firstMs + laterMs * newMisses * (untilKnown + onceMore)),
  };
}

/**
 * What a study day's new cards and reviews are counted from, as the day stood when it started,
 * across every deck (ADR 0283, ADR 0289, ADR 0335).
 */
export type DayLoad = {
  /** The reviews due in the day. */
  due: number;
  pace: Pace;
  /** The number of the study days before the day that its reviews are averaged with. */
  pastDays: number;
  /** The number of those days' review cards. */
  pastReviews: number;
  /** The time of one answer, which ADR 0085 counted a day's new cards by. */
  answerMs: { review: number; first: number };
};

/**
 * The load of a day with [due] reviews due, after [days], the window's study days, oldest first,
 * scheduled by [model].
 */
export function dayLoad(days: readonly StudyDayTotal[], due: number, model: Model): DayLoad {
  const past = days.slice(-(reviewAverageDays - 1));
  return {
    due,
    pace: paceOf(days, model),
    pastDays: past.length,
    pastReviews: past.reduce((sum, day) => sum + day.reviewCards, 0),
    answerMs: {
      review: answerMs(
        days,
        (day) => day.reviewMs,
        (day) => day.reviews,
      ),
      first: answerMs(
        days,
        (day) => day.firstMs,
        (day) => day.firstAnswers,
      ),
    },
  };
}

const minute = 60_000;

/** How long new cards may bring a day to at [minutes] a day, in milliseconds. */
function ceilingMs(minutes: number): number {
  return Math.trunc((minutes * minute * dayCeilingPercent) / 100);
}

/**
 * How many new cards a day of [load] takes at [minutes] a day, never below zero: the fewest of
 *
 * - those that fill the time the reviews leave, the reviews averaged over the `reviewAverageDays`
 *   study days to this one, so that one heavy or light day does not move the new cards;
 * - those that keep the day within `dayCeilingPercent` of the minutes;
 * - those whose reviews, `reviewsPerNewCard` a day for each, will fit in the minutes with them;
 * - those of ADR 0085's formula, so that a day finished by it stays finished when a client starts
 *   counting by this one.
 */
export function dailyNewCards(load: DayLoad, minutes: number): number {
  const { due, pace, pastDays, pastReviews, answerMs } = load;
  const day = minutes * minute;
  const reviews = due * pace.reviewMs;
  const averagedDays = pastDays + 1;
  return Math.max(
    0,
    Math.min(
      Math.trunc(
        (day * averagedDays - (pastReviews + due) * pace.reviewMs) / (averagedDays * pace.firstMs),
      ),
      Math.trunc((ceilingMs(minutes) - reviews) / pace.firstMs),
      Math.trunc(day / (pace.firstMs + reviewsPerNewCard * pace.reviewMs)),
      Math.trunc((day - due * answerMs.review) / answerMs.first),
    ),
  );
}

/**
 * How many review cards a day of [load] takes at [minutes] a day, at least one: as many as keep it
 * within `dayCeilingPercent` of the minutes.
 */
export function dailyReviews(load: DayLoad, minutes: number): number {
  return Math.max(1, Math.trunc(ceilingMs(minutes) / load.pace.reviewMs));
}

/**
 * The review and the new cards the study day after [days] is expected to take at [dailyMinutes] a day, and their whole
 * minutes, rounded up: of [due] reviews due before it ends and [unstarted] cards never answered,
 * across every deck. [days] are the study days of the window, oldest first, today's the last,
 * scheduled by [model].
 */
export function dayAfter(
  days: readonly StudyDayTotal[],
  {
    due,
    unstarted,
    dailyMinutes,
    model,
  }: { due: number; unstarted: number; dailyMinutes: number; model: Model },
): { reviews: number; fresh: number; minutes: number } {
  const load = dayLoad(days, due, model);
  const reviews = Math.min(due, dailyReviews(load, dailyMinutes));
  const fresh = Math.min(unstarted, dailyNewCards(load, dailyMinutes));
  return { reviews, fresh, minutes: sessionMinutes(reviews, fresh, load.pace) };
}

/**
 * How many study days after today the last of [remaining] never-reviewed cards is first answered,
 * when today takes [today] more of them and every later day [perDay]: 0 when today takes them all;
 * null when they are never all taken, with [perDay] zero and more left than today takes.
 */
export function daysToStartAll({
  remaining,
  today,
  perDay,
}: {
  remaining: number;
  today: number;
  perDay: number;
}): number | null {
  if (remaining <= today) return 0;
  if (perDay <= 0) return null;
  return Math.ceil((remaining - today) / perDay);
}

/**
 * What a choice of daily study minutes means, across every deck: the date of [today]'s study day,
 * as `calendarDate` gives it, its [load] as it stood when it started, the cards [started] in it,
 * and the [unstarted] cards never answered.
 */
export type MinutesPlan = {
  today: number;
  load: DayLoad;
  started: number;
  unstarted: number;
};

/**
 * At [minutes] a day by [plan]: the new cards left today, and how many study days after today the
 * last unstarted card is first answered (`daysToStartAll`), null when none is left or they are
 * never all taken.
 */
export function minutesPreview(
  plan: MinutesPlan,
  minutes: number,
): { fresh: number; after: number | null } {
  const perDay = dailyNewCards(plan.load, minutes);
  const fresh = Math.min(plan.unstarted, Math.max(0, perDay - plan.started));
  return {
    fresh,
    after:
      plan.unstarted === 0
        ? null
        : daysToStartAll({ remaining: plan.unstarted, today: fresh, perDay }),
  };
}

/** The whole minutes [reviews] reviews and [fresh] new cards take at [pace], rounded up. */
export function sessionMinutes(reviews: number, fresh: number, pace: Pace): number {
  return Math.ceil((reviews * pace.reviewMs + fresh * pace.firstMs) / 60_000);
}
