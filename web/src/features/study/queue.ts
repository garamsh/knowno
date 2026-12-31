import type { CardId } from "@/features/decks";

import type { Random } from "./random";

// The queue rules of study.md, in one place: which cards a session studies, in what order, and
// when a "Don't know" comes back. The counts the deck screens show come from the same rules.

/** The daily study minutes while the user has set none (ADR 0085). */
export const defaultDailyMinutes = 20;

/** The fewest daily study minutes the user can set. */
export const minDailyMinutes = 5;

/** The most daily study minutes the user can set. */
export const maxDailyMinutes = 180;

/** The step the daily minutes move by, on the phone's picker. */
export const dailyMinuteStep = 5;

/** How many of the latest study days before today the pace is read from. */
export const studyDayWindow = 30;

/** The half-life, in study days, of an answer's weight in the pace. */
export const paceHalfLife = 7;

/** The most of one answer's duration the pace counts, in milliseconds. */
export const answerCapMs = 30000;

/**
 * How many answers each default below counts as beside the user's own, so it gives way to them as
 * they come (ADR 0335), and the fewest answers of a kind for ADR 0085's pace of an answer.
 */
export const paceMinimum = 20;

/** The time one answer is taken to need before the user's own are known, in milliseconds. */
export const defaultAnswerMs = 10000;

/**
 * How many new cards in a hundred are taken to be missed at their first answer before the user's
 * own are known.
 */
export const defaultNewMissPercent = 24;

/**
 * How many review cards in a hundred are taken to be missed at their first answer of a day before
 * the user's own are known.
 */
export const defaultReviewMissPercent = 10;

/** The recall, in percent, a missed card is shown again at: the engine's `RESHOW_RECALL`. */
export const missedRecallPercent = 85;

/** The recall, in percent, a known card is shown again at: the engine's desired retention. */
export const knownRecallPercent = 90;

/**
 * How many study days, today the last, the reviews are averaged over to find the time left for new
 * cards.
 */
export const reviewAverageDays = 14;

/** How far past the daily minutes new cards may bring a day, in percent of them. */
export const dayCeilingPercent = 115;

/** How many review cards a day each new card a day is counted to bring later. */
export const reviewsPerNewCard = 4;

/** The local hour a study day starts at. */
export const studyDayStartHour = 4;

/** The fewest other cards shown before a "Don't know" card comes back. */
export const reshowGapMin = 3;

/** The most other cards shown before a "Don't know" card comes back. */
export const reshowGapMax = 5;

/**
 * The cards are in backlog when more than this many days of reviews are due: the due count
 * against this multiple of `dailyLoad`.
 */
export const backlogDays = 3;

/** How many consecutive cards of a backlog's order are shuffled together. */
export const backlogBucketSize = 10;

/** A day, in milliseconds. */
const day = 86_400_000;

/** When a reviewed card was last reviewed and is next due, in milliseconds since the epoch. */
export type CardState = {
  lastReview: number;
  due: number;
  /** The rest of its FSRS-7 memory; absent in one FSRS-6 computed. */
  fsrs7?: { stability: number; stabilityFast: number; difficulty: number };
};

/** The stored state of each reviewed card; a card never reviewed has none. */
export type CardStates = Partial<Record<CardId, CardState>>;

/** Today's study day as the queue reads it. Times are milliseconds since the epoch. */
export type StudyDay = {
  start: number;
  /** When the next study day starts. */
  end: number;
  /** How many new cards the day still takes: its new cards less those first answered in it. */
  newCardsLeft: number;
  /**
   * The cards answered in the day past its new cards and its reviews: studied on past the day's
   * plan, they are counted apart from it, never in its goal (ADR 0087).
   */
  extra: ReadonlySet<CardId>;
  /**
   * The due cards the day has no room for, across every deck. They keep their due time, so a later
   * day takes them before any due after them (ADR 0289).
   */
  waiting: ReadonlySet<CardId>;
};

const formats = new Map<string, Intl.DateTimeFormat>();

/** The wall-clock time in [timeZone] at [instant], as if it were UTC. */
function wallClock(instant: number, timeZone: string): number {
  let format = formats.get(timeZone);
  if (!format) {
    format = new Intl.DateTimeFormat("en-US", {
      timeZone,
      hourCycle: "h23",
      year: "numeric",
      month: "numeric",
      day: "numeric",
      hour: "numeric",
      minute: "numeric",
      second: "numeric",
    });
    formats.set(timeZone, format);
  }
  const parts = format.formatToParts(instant);
  const part = (type: Intl.DateTimeFormatPartTypes) =>
    Number(parts.find((entry) => entry.type === type)?.value);
  return Date.UTC(
    part("year"),
    part("month") - 1,
    part("day"),
    part("hour"),
    part("minute"),
    part("second"),
  );
}

/** The offset from UTC of [timeZone] at [instant], in milliseconds, to the second. */
function offsetAt(instant: number, timeZone: string): number {
  return wallClock(instant, timeZone) - Math.floor(instant / 1000) * 1000;
}

/**
 * The [studyDayStartHour] o'clock of the calendar date [year]-[month]-[date] in [timeZone], read
 * again at the instant it names so that a change of offset since that date's midnight applies.
 * Out-of-range dates roll over as `Date.UTC` rolls them.
 */
function startOn(year: number, month: number, date: number, timeZone: string): number {
  const wall = Date.UTC(year, month, date, studyDayStartHour);
  return wall - offsetAt(wall - offsetAt(wall, timeZone), timeZone);
}

/** When the study day holding [now] started: the latest 04:00 at or before it in [timeZone]. */
export function studyDayStart(now: number, timeZone: string): number {
  const wall = new Date(wallClock(now, timeZone));
  const back = wall.getUTCHours() < studyDayStartHour ? 1 : 0;
  return startOn(wall.getUTCFullYear(), wall.getUTCMonth(), wall.getUTCDate() - back, timeZone);
}

/** When the study day starting at [start] in [timeZone] ends: the start of the next one. */
export function studyDayEnd(start: number, timeZone: string): number {
  const wall = new Date(wallClock(start, timeZone));
  return startOn(wall.getUTCFullYear(), wall.getUTCMonth(), wall.getUTCDate() + 1, timeZone);
}

/** The date of the study day starting at [start] where the user was, as `YYYY-MM-DD`. */
export function studyDateOf(start: number, timeZone: string): string {
  return new Date(wallClock(start, timeZone)).toISOString().slice(0, 10);
}

/**
 * The calendar date, at midnight UTC, of the study day holding an instant in [timeZone]. A day's
 * start and end are worked out once and every instant between them takes its date, so dating a long
 * history costs one time-zone calculation a day studied, not one an answer.
 */
export function studyDates(timeZone: string): (instant: number) => number {
  // The days worked out, in the order of their starts.
  const days: { start: number; end: number; date: number }[] = [];
  return (instant) => {
    // The first day starting after the instant: the one before it is the only one to hold it.
    let low = 0;
    let high = days.length;
    while (low < high) {
      const middle = (low + high) >> 1;
      if ((days[middle]?.start ?? 0) <= instant) low = middle + 1;
      else high = middle;
    }
    const held = days[low - 1];
    if (held && instant < held.end) return held.date;
    const start = studyDayStart(instant, timeZone);
    const date = Date.parse(studyDateOf(start, timeZone));
    days.splice(low, 0, { start, end: studyDayEnd(start, timeZone), date });
    return date;
  };
}

/**
 * The study day holding [now] in [timeZone], which takes [newCards] new cards, and in which the
 * user first answered each card of [firstAnswers] at its time, across every deck, in the order
 * given. The day's new cards are those first answered in it in the order answered, up to
 * [newCards]; any first answered after them is `extra` (ADR 0087), with the [extraReviews]. The due
 * cards in [waiting] wait for a later day.
 */
export function studyDay(
  now: number,
  firstAnswers: Iterable<{ cardId: CardId; at: number }>,
  timeZone: string,
  newCards: number,
  {
    extraReviews = [],
    waiting = [],
  }: { extraReviews?: readonly CardId[]; waiting?: readonly CardId[] } = {},
): StudyDay {
  const start = studyDayStart(now, timeZone);
  const end = studyDayEnd(start, timeZone);
  // A stable sort, so answers at the same instant keep the order they were given in.
  const taken = [...firstAnswers]
    .filter(({ at }) => at >= start && at < end)
    .sort((a, b) => a.at - b.at);
  return {
    start,
    end,
    newCardsLeft: Math.max(0, newCards - taken.length),
    extra: new Set([...taken.slice(newCards).map(({ cardId }) => cardId), ...extraReviews]),
    waiting: new Set(waiting),
  };
}

/** What a session over some cards would study today, and whether its reviews are a backlog. */
export type TodayCount = { review: number; fresh: number; backlog: boolean };

/**
 * The cards a session studies: the due cards the day takes, then as many new ones as it has left,
 * oldest first. In a backlog the due cards come earliest due first.
 */
export type SelectedQueue<C> = {
  cards: C[];
  /** How many of `cards`, the last ones, are new. */
  fresh: number;
  backlog: boolean;
};

type Queueable = { id: CardId; createdAt: number };

/**
 * The reviews a day [states] ask for at their current intervals: the sum, over every reviewed
 * card, of one over its interval in days, at least one.
 */
export function dailyLoad(states: Iterable<CardState>): number {
  let load = 0;
  for (const state of states) load += 1 / Math.max((state.due - state.lastReview) / day, 1);
  return load;
}

/**
 * The cards a session in [day] studies, from [cards] and their stored [states]; a card is due
 * when it falls due before [day] ends. It takes every due card but those `StudyDay.waiting`, then as
 * many cards with no state as [day] has left, oldest first by creation time, ties in the order
 * given. The cards are in backlog when more than [backlogDays] of `dailyLoad` are due, waiting or
 * not: the due cards then come earliest due first, ties in the order given. `waiting` holds the due
 * cards that wait, earliest due first.
 */
export function selectQueue<C extends Queueable>(
  cards: readonly C[],
  states: CardStates,
  day: StudyDay,
): SelectedQueue<C> & { waiting: C[] } {
  const due: { card: C; due: number }[] = [];
  const reviewed: CardState[] = [];
  for (const card of cards) {
    const state = states[card.id];
    if (!state) continue;
    reviewed.push(state);
    if (state.due < day.end) due.push({ card, due: state.due });
  }
  // Array.prototype.sort is stable, so equal times keep the order given.
  const earliest = [...due].sort((a, b) => a.due - b.due);
  const backlog = due.length > backlogDays * dailyLoad(reviewed);
  const fresh = newCards(cards, states).slice(0, day.newCardsLeft);
  const waits = ({ card }: { card: C }) => day.waiting.has(card.id);
  return {
    cards: [
      ...(backlog ? earliest : due).filter((entry) => !waits(entry)).map(({ card }) => card),
      ...fresh,
    ],
    fresh: fresh.length,
    backlog,
    waiting: earliest.filter(waits).map(({ card }) => card),
  };
}

/**
 * The cards of [cards] with no stored state in [states], oldest first by creation time, ties in
 * the order given: the order the day's new cards are taken in, and those past them.
 */
export function newCards<C extends Queueable>(cards: readonly C[], states: CardStates): C[] {
  // Array.prototype.sort is stable, so equal times keep the order given.
  return cards.filter((card) => !states[card.id]).sort((a, b) => a.createdAt - b.createdAt);
}

/**
 * The cards a session opens with, in an order drawn from [random]: [queue]'s due cards, then its
 * new ones, oldest first, so a card due comes before every new one (ADR 0290). The session puts the
 * cards still on "모른다" back itself.
 *
 * Every order of the due cards is equally likely, but in a backlog, where each run of
 * [backlogBucketSize] consecutive ones is shuffled in its place, so earlier due cards still come
 * first. Each draw picks the next card from those of its run not yet placed, the first of them on
 * a draw of 0.
 */
export function orderQueue<C>(queue: SelectedQueue<C>, random: Random): C[] {
  const due = queue.cards.slice(0, queue.cards.length - queue.fresh);
  const run = queue.backlog ? backlogBucketSize : Math.max(due.length, 1);
  const ordered: C[] = [];
  for (let start = 0; start < due.length; start += run) {
    const remaining = due.slice(start, start + run);
    while (remaining.length > 0) {
      ordered.push(...remaining.splice(random.nextInt(remaining.length), 1));
    }
  }
  ordered.push(...queue.cards.slice(due.length));
  return ordered;
}

/**
 * Puts [card] back into [queue], the cards still to show with the next one first, so that a
 * gap drawn from [random] between [reshowGapMin] and [reshowGapMax] other cards come before
 * it, or as many as remain.
 */
export function reinsert<C>(queue: C[], card: C, random: Random): void {
  const gap = reshowGapMin + random.nextInt(reshowGapMax - reshowGapMin + 1);
  queue.splice(Math.min(gap, queue.length), 0, card);
}
