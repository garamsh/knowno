/**
 * The first study day whose goal is kept: the day the privacy policy that names the goals takes
 * effect, from which `save_day_goals` keeps them too. A day before it counts as met with an answer.
 */
export const firstGoalDay = "2027-01-04";

/**
 * What a study day asked of the user: its date where the user was, how many cards its goal held,
 * how many of them are finished, and whether the day is met.
 */
export type DayGoal = { day: string; goal: number; finished: number; met: boolean };

/**
 * The [day] at the [goal] the app set (ADR 0366), with [finished] distinct cards answered in it,
 * kept up to the goal: the databases of installed apps refuse a row with more.
 */
export function countedGoal(day: string, goal: number, finished: number, met: boolean): DayGoal {
  return { day, goal, finished: Math.min(finished, goal), met };
}

/**
 * The one goal two copies of a day make, as the server's `save_day_goals` merges them: the goal is
 * the [stored] one, unless it holds no card and the other does; the most finished of either, up to
 * that goal; and met once either is or they reach it. supabase/fixtures/study-goals/day-merge.json holds both to it.
 */
export function mergeDayGoals(stored: DayGoal, saved: DayGoal): DayGoal {
  const goal = stored.goal > 0 ? stored.goal : saved.goal;
  const finished = Math.max(stored.finished, saved.finished);
  const met = stored.met || saved.met || (goal > 0 && finished >= goal);
  return countedGoal(stored.day, goal, finished, met);
}

/** Whether [a] and [b] say the same of their day. */
export function sameGoal(a: DayGoal, b: DayGoal): boolean {
  return a.goal === b.goal && a.finished === b.finished && a.met === b.met;
}

/** How long after its study day ended a session still finishes it: until 07:00. */
const finishedLateMs = 3 * 3_600_000;

/** Whether an answer given at [now] still finishes the study day that ended at [end], in a session opened in it. */
export function stillFinishes(end: number, now: number): boolean {
  return now < end + finishedLateMs;
}

/** A [day] that held no card. */
export function restDay(day: string): DayGoal {
  return { day, goal: 0, finished: 0, met: false };
}

/** [goal] as `save_day_goals` takes it, edited at [editedAt]. */
export function goalRow(goal: DayGoal, editedAt: number) {
  return { ...goal, updated_at: new Date(editedAt).toISOString() };
}
