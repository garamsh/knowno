import type { CardId, DeckId } from "@/features/decks";

import { type DailyGoal, dailyGoalOf, dueCountsOf, leastGoalDays, ownGoalDays } from "./daily-goal";
import { dayCountOf } from "./day-count";
import { type ExamToday, examDayOf } from "./exam-today";
import { newCards, paceMinimum, studyDateOf } from "./queue";
import type { Today } from "./read-today";
import { paceOf, sessionMinutes } from "./study-time";
import { type DayTime, reviewLimitOf, timeAskOf, timeDayOf } from "./time-goal";

/** Today's goal over every deck (ADR 0366), as app/lib/study/src/day_progress.dart counts it. */
export type DayProgress = {
  /** How many cards the goal holds. */
  goal: number;
  /** The distinct cards answered "안다" today, past the goal too (ADR 0389). */
  finished: number;
  /** The distinct cards answered today, whatever the answer. */
  drawn: number;
  /** The cards of every deck. */
  cards: number;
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
  /**
   * The minutes of the picked time, an exam being on or not, and 10 where none was picked: null
   * where the time does not count days, and then nothing of it shows.
   */
  studyMinutes: number | null;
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
    drawnOnShort,
    history,
    studyTime,
    timeZone,
  }: Today,
  every: readonly { id: CardId; createdAt: number; deckId?: DeckId }[],
  exam: ExamToday | null = null,
): DayProgress {
  const count = dayCountOf(answers);
  const answered = count.drawn;
  // A card missed and since deleted cannot be finished any more.
  const live = new Set(every.map(({ id }) => id));
  const gone = [...answered].filter((id) => !count.finished.has(id) && !live.has(id)).length;
  const date = studyDateOf(day.start, timeZone);
  const stored = goals.find((goal) => goal.day === date);
  const before = goals.filter((goal) => goal.day < date).slice(0, leastGoalDays);
  const due = dueCountsOf(states, { start: day.start, timeZone, answered, before: starting });
  const unstarted = newCards(every, states).length + startedToday;
  const reviewed = Object.keys(starting).length;
  const head = ({ cards, reviews }: DailyGoal) => ({
    reviews: Math.max(0, reviews - reviewed),
    fresh: Math.max(0, cards - reviews - startedToday),
  });
  // The picked time's day (ADR 0381). A goal is stored only with an answer, so a time picked before
  // the day's first one counts it.
  const timed = ({ chosen, days }: NonNullable<typeof studyTime>) => {
    const basis = { due, unstarted, pace: paceOf(daysBefore, model) };
    const day = timeDayOf(chosen, basis);
    const cards = stored ? Math.min(stored.goal, due.today + unstarted) : day.reviews + day.fresh;
    // Of a stored goal, the reviews due fill it first and new cards the rest.
    const reviews = stored ? Math.max(Math.min(cards, due.today), cards - unstarted) : day.reviews;
    const answers = daysBefore.reduce((sum, day) => sum + day.reviews + day.firstAnswers, 0);
    const goal = {
      cards,
      reviews,
      minutes:
        daysBefore.length >= ownGoalDays && answers < paceMinimum
          ? null
          : sessionMinutes(reviews, cards - reviews, basis.pace),
      reviewsDue: due.today > 0,
    };
    const time: DayTime = {
      chosen,
      stretched: reviews * basis.pace.reviewMs > chosen * 60_000,
      basis,
      ask: timeAskOf(chosen, days, { due: due.today, limit: reviewLimitOf(chosen, basis.pace) }),
    };
    return { ...goal, due: due.today, head: head(goal), time };
  };
  const ordinary = () => {
    if (studyTime) return timed(studyTime);
    const goal = dailyGoalOf(daysBefore, {
      due,
      unstarted,
      // A day kept short of its goal is counted by the cards it drew (`drawnOnShort`).
      reachedAll: before.every(
        ({ day, goal, finished }) => finished >= goal || (drawnOnShort.get(day) ?? 0) >= goal,
      ),
      model,
      kept: stored?.goal,
    });
    return { ...goal, due: due.today, head: head(goal), time: null };
  };
  const counted = exam
    ? {
        ...examDayOf(exam, {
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
        }),
        time: null,
      }
    : ordinary();
  const { minutes, reviewsDue } = counted;
  let { cards, reviews, head: held } = counted;
  const most = due.today + unstarted - gone;
  if (cards > most) {
    cards = most;
    reviews = Math.min(reviews, most);
    held = head({ ...counted, cards, reviews });
  }
  const finished = count.finished.size;
  return {
    goal: cards,
    finished,
    drawn: answered.size,
    cards: every.length,
    due: counted.due,
    reviews,
    head: held,
    met: stored?.met === true || (finished > 0 && (!reviewsDue || finished >= cards)),
    minutes,
    time: counted.time,
    studyMinutes: studyTime?.chosen ?? null,
  };
}
