import type { CardId, DeckId } from "@/features/decks";

import { dailyGoalOf, dueCountsOf, leastGoalDays } from "./daily-goal";
import { type ExamToday, examDayOf } from "./exam-today";
import { newCards, studyDateOf } from "./queue";
import type { Today } from "./read-today";
import type { DayTime } from "./time-goal";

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
  /** The picked study time, where today is counted from it (ADR 0381), else null. */
  time: DayTime | null;
};

/**
 * Where today stands, with [every] card of every deck. A goal stored for the day stands. Until one
 * is, it is counted from the day as it stood when it started, so answering does not move it. While
 * [exam] is on, it is counted from its notes' cards (`examDayOf`).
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
    history,
    timeZone,
  }: Today,
  every: readonly { id: CardId; createdAt: number; deckId?: DeckId }[],
  exam: ExamToday | null = null,
): DayProgress {
  const answered = new Set(answers.map(({ cardId }) => cardId));
  const date = studyDateOf(day.start, timeZone);
  const stored = goals.find((goal) => goal.day === date);
  const before = goals.filter((goal) => goal.day < date).slice(0, leastGoalDays);
  const due = dueCountsOf(states, { start: day.start, timeZone, answered, before: starting });
  const unstarted = newCards(every, states).length + startedToday;
  const ordinary = () => {
    const goal = dailyGoalOf(daysBefore, {
      due,
      unstarted,
      reachedAll: before.every(({ goal, finished }) => finished >= goal),
      model,
      kept: stored?.goal,
    });
    const reviewed = Object.keys(starting).length;
    return {
      ...goal,
      due: due.today,
      head: {
        reviews: Math.max(0, goal.reviews - reviewed),
        fresh: Math.max(0, goal.cards - goal.reviews - startedToday),
      },
    };
  };
  const counted = exam
    ? examDayOf(exam, {
        chosen: every.flatMap(({ id, deckId }) =>
          deckId && exam.deckIds.includes(deckId) ? [id] : [],
        ),
        states,
        history,
        start: day.start,
        timeZone,
        days: daysBefore,
        model,
        kept: stored?.goal,
        most: due.today + unstarted,
      })
    : ordinary();
  const { cards, reviews, minutes, reviewsDue, head } = counted;
  const finished = answered.size;
  return {
    goal: cards,
    finished,
    due: counted.due,
    reviews,
    head,
    met: stored?.met === true || (finished > 0 && (!reviewsDue || finished >= cards)),
    minutes,
    time: null,
  };
}
