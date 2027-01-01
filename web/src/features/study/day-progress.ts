import type { CardId } from "@/features/decks";

import { dailyGoalOf, dueCountsOf, leastGoalDays } from "./daily-goal";
import { newCards, studyDateOf, studyDayEnd } from "./queue";
import type { Today } from "./read-today";

/** Today's goal over every deck (ADR 0366), as app/lib/study/src/day_progress.dart counts it. */
export type DayProgress = {
  /** How many cards the goal holds. */
  goal: number;
  /** The distinct cards answered today, past the goal too. */
  finished: number;
  /** The reviews the day had due as it started, and those of them the goal holds. */
  due: number;
  reviews: number;
  /** The reviews and new cards the goal still holds, which a session takes first. */
  head: { reviews: number; fresh: number };
  met: boolean;
  /** The whole minutes the goal takes, null where too few answers tell them. */
  minutes: number | null;
};

/**
 * Where today stands, with [every] card of every deck. A goal stored for the day stands. Until one
 * is, it is counted from the day as it stood when it started, so answering does not move it.
 */
export function readDayProgress(
  {
    answers,
    daysBefore,
    before: starting,
    goals,
    day,
    model,
    startedToday,
    states,
    timeZone,
  }: Today,
  every: readonly { id: CardId; createdAt: number }[],
): DayProgress {
  const answered = new Set(answers.map(({ cardId }) => cardId));
  const date = studyDateOf(day.start, timeZone);
  const stored = goals.find((goal) => goal.day === date);
  const before = goals.filter((goal) => goal.day < date).slice(0, leastGoalDays);
  const due = dueCountsOf(states, { start: day.start, timeZone, answered, before: starting });
  const { cards, reviews, minutes, reviewsDue } = dailyGoalOf(daysBefore, {
    due,
    unstarted: newCards(every, states).length + startedToday,
    reachedAll: before.every(({ goal, finished }) => finished >= goal),
    model,
    kept: stored?.goal,
  });
  const finished = answered.size;
  const end = studyDayEnd(day.start, timeZone);
  const reviewed = Object.values(starting).filter((state) => state && state.due < end).length;
  return {
    goal: cards,
    finished,
    due: due.today,
    reviews,
    head: {
      reviews: Math.max(0, reviews - reviewed),
      fresh: Math.max(0, cards - reviews - startedToday),
    },
    met: stored?.met === true || (finished > 0 && (!reviewsDue || finished >= cards)),
    minutes,
  };
}
