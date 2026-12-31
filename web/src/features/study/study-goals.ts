/**
 * The first study day whose goal, counted from the daily minutes, is kept: one that never comes, so
 * none is, and a day with an answer counts as met. The server keeps none either (ADR 0368).
 */
export const firstGoalDay = "9999-01-01";

/**
 * What a study day asked of the user (ADR 0331): its date where the user was, the cards its plan
 * held, how many of them are finished, and whether that finished the day.
 */
export type DayGoal = { day: string; goal: number; finished: number; met: boolean };

/**
 * The goal of a [day] with an answer in it, with [done] cards of its plan done and [left] left:
 * with none left it is met, even where the cards were deleted.
 */
export function goalOf(day: string, done: number, left: number): DayGoal {
  return { day, goal: done + left, finished: done, met: left === 0 };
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

/**
 * How the day's goal over every deck stands as a session goes on: the cards of the day's plan when
 * the session opened, and those of them done, less the ones its own decks had done by then.
 */
export type SessionGoal = { day: string; done: number; total: number };

/** The day's goal with [done] cards done of the session's own decks. */
export function goalWith(goal: SessionGoal, done: number): DayGoal {
  const finished = Math.max(0, Math.min(goal.total, goal.done + done));
  return goalOf(goal.day, finished, goal.total - finished);
}

/** [goal] as `save_study_goals` takes it, edited at [editedAt]. */
export function goalRow(goal: DayGoal, editedAt: number) {
  return { ...goal, updated_at: new Date(editedAt).toISOString() };
}
