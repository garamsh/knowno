import {
  answerCapMs,
  dayCeilingPercent,
  defaultAnswerMs,
  defaultNewCardMs,
  defaultReviewCardMs,
  paceHalfLife,
  paceMinimum,
  reviewAverageDays,
  reviewsPerNewCard,
} from "./queue";

// The day's new cards from the user's daily study minutes and pace, by the rules of study.md, as
// app/lib/study/src/study_time.dart computes them.

/**
 * One study day's answers, each counted up to `answerCapMs`: the time and number of the answers
 * that were not their card's first, and of those that were; and the time and number of the day's
 * review cards, those with an answer before the day, every answer to one counted. A card first
 * answered in the day is a new card, whose later answers in it are reviews too.
 */
export type StudyDayTotal = {
  reviewMs: number;
  reviews: number;
  firstMs: number;
  firstAnswers: number;
  reviewCardMs: number;
  reviewCards: number;
};

/**
 * How long one card takes the user in a study day, every answer to it counted, in whole
 * milliseconds: a review card, and a new card on its first day.
 */
export type Pace = { reviewMs: number; firstMs: number };

/** An answer's time as the day's study time and the pace count it, up to `answerCapMs`. */
export function cappedMs(durationMs: number): number {
  return Math.min(durationMs, answerCapMs);
}

/** The pace while the user's own is unknown. */
export const unknownPace: Pace = { reviewMs: defaultReviewCardMs, firstMs: defaultNewCardMs };

/**
 * The time of one of a kind over [days], the study days of the window, oldest first: the sum of
 * [ms] over the sum of [n], each day weighted 0.5^(age / `paceHalfLife`), in whole milliseconds, at
 * least one; or [unknown] with fewer than `paceMinimum` of the kind.
 */
function weightedMs(
  days: readonly StudyDayTotal[],
  ms: (day: StudyDayTotal) => number,
  n: (day: StudyDayTotal) => number,
  unknown: number,
): number {
  let time = 0;
  let number = 0;
  let count = 0;
  days.forEach((day, index) => {
    const weight = 0.5 ** ((days.length - 1 - index) / paceHalfLife);
    time += weight * ms(day);
    number += weight * n(day);
    count += n(day);
  });
  return count < paceMinimum ? unknown : Math.max(1, Math.round(time / number));
}

/**
 * The user's pace over [days], the study days of the window, oldest first, each kind's from its
 * cards in them, or `unknownPace`'s with fewer than `paceMinimum` of them.
 */
export function paceOf(days: readonly StudyDayTotal[]): Pace {
  return {
    reviewMs: weightedMs(
      days,
      (day) => day.reviewCardMs,
      (day) => day.reviewCards,
      defaultReviewCardMs,
    ),
    firstMs: weightedMs(
      days,
      (day) => day.reviewMs + day.firstMs - day.reviewCardMs,
      (day) => day.firstAnswers,
      defaultNewCardMs,
    ),
  };
}

/**
 * What a study day's new cards and reviews are counted from, as the day stood when it started,
 * across every deck (ADR 0283, ADR 0289).
 */
export type DayLoad = {
  /** The reviews due in the day. */
  due: number;
  pace: Pace;
  /** The number of the study days before the day that its reviews are averaged with. */
  pastDays: number;
  /** The time of those days' review cards. */
  pastReviewMs: number;
  /** The time of one answer, which ADR 0085 counted a day's new cards by. */
  answerMs: { review: number; first: number };
};

/** The load of a day with [due] reviews due, after [days], the window's study days, oldest first. */
export function dayLoad(days: readonly StudyDayTotal[], due: number): DayLoad {
  const past = days.slice(-(reviewAverageDays - 1));
  return {
    due,
    pace: paceOf(days),
    pastDays: past.length,
    pastReviewMs: past.reduce((sum, day) => sum + day.reviewCardMs, 0),
    answerMs: {
      review: weightedMs(
        days,
        (day) => day.reviewMs,
        (day) => day.reviews,
        defaultAnswerMs,
      ),
      first: weightedMs(
        days,
        (day) => day.firstMs,
        (day) => day.firstAnswers,
        defaultAnswerMs,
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
  const { due, pace, pastDays, pastReviewMs, answerMs } = load;
  const day = minutes * minute;
  const reviews = due * pace.reviewMs;
  const averagedDays = pastDays + 1;
  return Math.max(
    0,
    Math.min(
      Math.trunc((day * averagedDays - pastReviewMs - reviews) / (averagedDays * pace.firstMs)),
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
 * What a choice of daily study minutes means, across every deck: today's [load] as it stood when
 * it started, the cards [started] in it, and the [unstarted] cards never answered.
 */
export type MinutesPlan = {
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
