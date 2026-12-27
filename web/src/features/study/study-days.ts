import { type DayGoal, goalOf } from "./study-goals";
import { type DayPlan, leftOf } from "./today-list";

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
export type CountedDays = { streak: number; week: StudiedDay[] };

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

/** How today stands as its [plan] says, [met] already or not. */
export function todayState(plan: DayPlan<unknown>, answered: boolean, met: boolean): DayState {
  const { goal, finished } = goalOf("", plan.done.size, leftOf(plan));
  if (met || (answered && finished === goal)) return "met";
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
