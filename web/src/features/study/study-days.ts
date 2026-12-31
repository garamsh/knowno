import { fullGrass } from "@/design/home-grass-layout";

import type { DayGoal } from "./study-goals";

/**
 * How a study day stands towards its goal (ADR 0331): `met`, as is a day with an answer and no goal
 * stored; `finished` of its `goal` cards, short of it; `rest`, a day that held no card, which
 * neither ends a streak nor adds to one; or `missed`.
 */
export type DayState = "met" | { finished: number; goal: number } | "rest" | "missed";

/** A study day's calendar date, at midnight UTC, and how it stands towards its goal. */
export type StudiedDay = { date: number; state: DayState };

/**
 * Study days in a row whose goal was met, today's included once it is, and how each of the last seven
 * stands, today's last, both as 홈 shows them.
 */
export type CountedDays = {
  streak: number;
  week: StudiedDay[];
  /** How many days the grass on 홈 has grown by, today's included once its goal is met, and whether that is one more. */
  grass: number;
  grew: boolean;
};

/** [CountedDays], and the cards today has left over every deck, with the whole minutes they take. */
export type CountedToday = CountedDays & { left: { cards: number; minutes: number } };

/** How the day with the stored [goal], or none, stands, [answered] or not. */
export function dayStateOf(goal: DayGoal | undefined, answered: boolean): DayState {
  if (goal?.met) return "met";
  if (goal && goal.goal > 0) return { finished: goal.finished, goal: goal.goal };
  if (answered) return "met";
  return goal ? "rest" : "missed";
}

/** The date [days] days after [day], as `YYYY-MM-DD`. */
export function dateAfter(day: string, days: number): string {
  const date = new Date(`${day}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

/**
 * The state of each study day from [first] to [today], oldest first, from the stored [goals] by day
 * and the dates [answered] in. A goal stored for a day after [today] is not read.
 */
export function dayStates(
  goals: ReadonlyMap<string, DayGoal>,
  answered: ReadonlySet<string>,
  first: string,
  today: string,
): DayState[] {
  const states: DayState[] = [];
  for (let day = first; day <= today; day = dateAfter(day, 1)) {
    states.push(dayStateOf(goals.get(day), answered.has(day)));
  }
  return states;
}

/**
 * How many days in a row were met up to today, the last of [days]: counted back from today where it
 * is met, else from the day before, so a day not finished yet ends nothing.
 */
export function streakOf(days: readonly DayState[]): number {
  let count = 0;
  for (let index = days.length - 1; index >= 0; index -= 1) {
    const day = days[index];
    if (day === "met") count += 1;
    else if (day !== "rest" && index < days.length - 1) break;
  }
  return count;
}

/** The most days in a row met in [days]. */
export function bestStreakOf(days: readonly DayState[]): number {
  let best = 0;
  let run = 0;
  for (const day of days) {
    if (day === "met") run += 1;
    else if (day !== "rest") run = 0;
    best = Math.max(best, run);
  }
  return best;
}

/** How many days a day short of its goal takes from the grass. */
const grassLost = 3;

/** How many study days the grass is counted over, today's included: a year's. */
export const grassWindow = 365;

/**
 * How many days the grass on 홈 has grown by over [days], oldest first and all gone by, from 0 to
 * `fullGrass` (ADR 0342): a day met adds one, one short of its goal or missed takes `grassLost`, and
 * one that held no card changes nothing.
 */
export function grassOver(days: readonly DayState[]): number {
  let grass = 0;
  for (const day of days) {
    if (day === "met") grass = Math.min(fullGrass, grass + 1);
    else if (day !== "rest") grass = Math.max(0, grass - grassLost);
  }
  return grass;
}

/** The grass of [before], the days before today, with [today]: a day not over yet takes nothing. */
export const grassWith = (before: number, today: DayState) =>
  today === "met" ? Math.min(fullGrass, before + 1) : before;

/** The grass of the days before [today] over `grassWindow`, from the stored [goals] and the dates [answered] in. */
export const grassBefore = (
  goals: ReadonlyMap<string, DayGoal>,
  answered: ReadonlySet<string>,
  today: string,
): number =>
  grassOver(dayStates(goals, answered, dateAfter(today, 1 - grassWindow), dateAfter(today, -1)));

/**
 * Whether today counts as studied, with [studied] cards answered in it: it does once they reach
 * [target] cards, one at least.
 */
export function countsToday(studied: number, target: number): boolean {
  return studied > 0 && studied >= target;
}

/** How today stands towards its [goal], [met] at any time or not. */
export function todayState({ goal, finished }: DayGoal, met: boolean): DayState {
  if (met) return "met";
  return goal === finished ? "rest" : { finished, goal };
}

/** [row] of `study_goals`, or null where this version cannot read it. */
export function parseGoal(row: unknown): DayGoal | null {
  if (typeof row !== "object" || row === null) return null;
  const { day, goal, finished, met } = row as Partial<Record<keyof DayGoal, unknown>>;
  return typeof day === "string" &&
    typeof goal === "number" &&
    typeof finished === "number" &&
    typeof met === "boolean"
    ? { day, goal, finished, met }
    : null;
}
