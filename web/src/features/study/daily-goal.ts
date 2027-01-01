import type { CardId } from "@/features/decks";

import { paceMinimum, studyDayEnd } from "./queue";
import { type Pace, paceOf, sessionMinutes, type StudyDayTotal } from "./study-time";
import type { Model } from "./waiting-cards";

// The goal the app sets for a study day (ADR 0366), as app/lib/study/src/daily_goal.dart counts it.
// Both are tested on supabase/fixtures/study-day/goal.json.

/** The minutes a goal is counted from until `ownGoalDays` study days are known. */
const starterGoalMinutes = 5;

/** How many study days it takes before a goal turns to the user's own amount. */
export const ownGoalDays = 7;

/**
 * How many study days it takes until a goal is the user's own alone, and how many of the latest
 * their usual amount is read from.
 */
const usualGoalDays = 14;

/** The latest study days the least goal while new cards are left is read from. */
export const leastGoalDays = 7;

/** The fewest cards a goal comes down to while new cards are left. */
const leastGoalCards = 5;

/**
 * The reviews of a study day, across every deck, as it stood when it started: those due before it
 * ends; of them, those due before it started; and those due within seven study days, the day's
 * first, the overdue left out.
 */
export type DueCounts = { today: number; overdue: number; week: number };

/**
 * The goal of a study day: how many cards, each once; how many of them are reviews, the rest new;
 * the whole minutes they take, null where too few answers tell it; and whether the day has reviews
 * due, without which one answer meets it.
 */
export type DailyGoal = {
  cards: number;
  reviews: number;
  minutes: number | null;
  reviewsDue: boolean;
};

/** The fewest and most new cards a day past no twice the usual cards adds to its reviews. */
const leastNewShare = 5;
const mostNewShare = 15;

/**
 * The [DueCounts] of the study day starting at [start] in [timeZone], from the [states] of the live
 * cards: a card [answered] in it is one of the day's reviews where it has a state [before] the day,
 * which tells whether it was overdue or of the week, and not at all without one, as a card started
 * in it.
 */
export function dueCountsOf(
  states: Partial<Record<CardId, { due: number }>>,
  {
    start,
    timeZone,
    answered,
    before,
  }: {
    start: number;
    timeZone: string;
    answered: ReadonlySet<CardId>;
    before: Partial<Record<CardId, { due: number }>>;
  },
): DueCounts {
  const end = studyDayEnd(start, timeZone);
  let weekEnd = end;
  for (let day = 1; day < 7; day += 1) weekEnd = studyDayEnd(weekEnd, timeZone);
  const counts = { today: 0, overdue: 0, week: 0 };
  const unanswered = Object.entries(states).filter(([card]) => !answered.has(card as CardId));
  const earlier = Object.values(before).filter((state) => state !== undefined);
  counts.today = earlier.length;
  for (const [, state] of unanswered) if (state && state.due < end) counts.today += 1;
  for (const { due } of [...unanswered.flatMap(([, state]) => state ?? []), ...earlier]) {
    if (due < start) counts.overdue += 1;
    else if (due < weekEnd) counts.week += 1;
  }
  return counts;
}

/**
 * The goal of the study day after [days], the study days of the window, oldest first, with the
 * reviews [due] and [unstarted] cards never answered. [reachedAll] is whether each of the last
 * `leastGoalDays` study days reached its stored goal, one without a stored goal counting as reached.
 * A goal [kept] for the day already stands, for as many cards as the day still has.
 */
export function dailyGoalOf(
  days: readonly StudyDayTotal[],
  {
    due,
    unstarted,
    reachedAll,
    model,
    kept,
  }: { due: DueCounts; unstarted: number; reachedAll: boolean; model: Model; kept?: number },
): DailyGoal {
  const pace = paceOf(days, model);
  const cards =
    kept === undefined
      ? cardsOf(days, due, unstarted, reachedAll, pace)
      : Math.min(kept, due.today + unstarted);
  // A goal past the reviews of the day's is filled with new cards, as far as there are any.
  const reviews = Math.max(
    Math.min(cards, dayShares(due, usualCards(days), unstarted).reviews),
    cards - unstarted,
  );
  const answers = days.reduce((sum, day) => sum + day.reviews + day.firstAnswers, 0);
  return {
    cards,
    reviews,
    minutes:
      days.length >= ownGoalDays && answers < paceMinimum
        ? null
        : sessionMinutes(reviews, cards - reviews, pace),
    reviewsDue: due.today > 0,
  };
}

function cardsOf(
  days: readonly StudyDayTotal[],
  due: DueCounts,
  unstarted: number,
  reachedAll: boolean,
  pace: Pace,
): number {
  const starter = starterCards(due.today, unstarted, pace);
  if (days.length < ownGoalDays) return starter;
  const least = unstarted === 0 ? 0 : leastCards(days, starter, reachedAll);
  // A goal moves to the user's own by an eighth a day.
  const steps = usualGoalDays - ownGoalDays + 1;
  const own = Math.min(days.length - ownGoalDays + 1, steps);
  const from = unstarted === 0 ? starter : least;
  const shares = dayShares(due, medianCards(days, usualGoalDays), unstarted);
  const theirs = shares.reviews + shares.fresh;
  const moved = Math.floor((from * (steps - own) + theirs * own + steps / 2) / steps);
  return Math.min(Math.max(moved, least), due.today + unstarted);
}

/** The cards `starterGoalMinutes` hold at [pace], reviews first. */
function starterCards(due: number, unstarted: number, pace: Pace): number {
  const time = starterGoalMinutes * 60_000;
  const reviews = Math.min(due, Math.floor(time / pace.reviewMs));
  const fresh = Math.min(unstarted, Math.floor((time - reviews * pace.reviewMs) / pace.firstMs));
  return reviews + fresh;
}

/**
 * The fewest cards a goal holds while new cards are left: the [starter]'s, or what the user does
 * where that is less, moved up by an eighth of the starter's once every one of the last days
 * reached its goal.
 */
function leastCards(days: readonly StudyDayTotal[], starter: number, reachedAll: boolean): number {
  const step = reachedAll ? Math.ceil(starter / 8) : 0;
  return Math.max(leastGoalCards, Math.min(starter, medianCards(days, leastGoalDays) + step));
}

/**
 * The cards the user usually answers a day, by [days], the study days of the window, oldest first:
 * null with none to tell it.
 */
export function usualCards(days: readonly StudyDayTotal[]): number | null {
  return days.length === 0 ? null : medianCards(days, usualGoalDays);
}

/**
 * The reviews of a day's goal: the day's [due], or, past twice the [usual] cards, the usual ones or
 * what keeps the reviews waiting from growing: the week's mean a day and a fourteenth of the overdue,
 * up to twice the usual.
 */
export function reviewGoalOf(due: DueCounts, usual: number): number {
  if (due.today <= 2 * usual) return due.today;
  const keepsUp = Math.ceil((2 * due.week + due.overdue) / 14);
  return Math.max(usual, Math.min(2 * usual, keepsUp));
}

/**
 * What the user's own goal holds: the reviews of `reviewGoalOf`, every one due with no [usual] to
 * tell, and beside them the new cards, of the [unstarted] ones: a fifth of the reviews, from
 * `leastNewShare` to `mostNewShare`, and `leastNewShare` past twice the usual cards.
 */
export function dayShares(
  due: DueCounts,
  usual: number | null,
  unstarted: number,
): { reviews: number; fresh: number } {
  const reviews = usual === null ? due.today : reviewGoalOf(due, usual);
  const backlogged = usual !== null && due.today > 2 * usual;
  const share = backlogged
    ? leastNewShare
    : Math.min(mostNewShare, Math.max(leastNewShare, Math.ceil(reviews / 5)));
  return { reviews, fresh: Math.min(unstarted, share) };
}

/**
 * The median of the cards answered in each of the last [count] of [days], the lower of two in the
 * middle.
 */
function medianCards(days: readonly StudyDayTotal[], count: number): number {
  const cards = days
    .slice(-count)
    .map((day) => day.reviewCards + day.firstAnswers)
    .sort((a, b) => a - b);
  return cards[Math.floor((cards.length - 1) / 2)] ?? 0;
}
