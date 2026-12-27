import "server-only";

import { type CardId, type LibraryFailure, readDeckList } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { readyServerEngine } from "./engine-server";
import { studyDateOf, studyDayEnd, studyDayStart } from "./queue";
import { newCardsOn, readStreakBefore, readTimeZone, readToday, type Today } from "./read-today";
import {
  type CountedDays,
  type CountedToday,
  dateAfter,
  dayStateOf,
  grassBefore,
  grassWindow,
  grassWith,
  parseGoal,
  todayState,
} from "./study-days";
import { type DayGoal, firstGoalDay, goalOf, goalRow, restDay } from "./study-goals";
import { sessionMinutes } from "./study-time";
import { countDay, type DayPlan, dayPlanOf, leftOf } from "./today-list";

/** What the goals kept say of the days up to today. */
export type KeptDays = {
  /** The latest goals kept, of `grassWindow` days at least where as many are, by day. */
  goals: ReadonlyMap<string, DayGoal>;
  /** How many days in a row were met up to the day before today. */
  streakBefore: number;
  /** Whether today was met at any time. */
  met: boolean;
  /** The streak and its week, today's last; no week where `readToday` read none. */
  days: CountedDays;
};

/**
 * Keeps the study days' goals a page's read shows to have changed apart from an answer, as the
 * phone keeps them (ADR 0331). [cards] are those of every deck, and [plan] the day's over them.
 *
 * - Today's, once it has an answer: a card added or deleted since, or an answer after 04:00 in a
 *   session of the day before, changes it.
 * - Before today's first answer, each day since the last with an answer or a goal, as one that held
 *   no card, up to the first that did, which was missed. No memory changes without an answer, so
 *   each such day is counted from the memories as they stand.
 *
 * Returns what the goals then say, or why it could not.
 */
export async function keepGoals(
  today: Today,
  cards: readonly { id: CardId; createdAt: number }[],
  plan: DayPlan<unknown>,
): Promise<{ kept: KeptDays } | { failure: ServerFailure | "unreadable" }> {
  const { day, timeZone } = today;
  const date = studyDateOf(day.start, timeZone);
  const answered = today.answers.length > 0;
  // A day whose goal is not kept is met by its first answer.
  if (date < firstGoalDay) {
    const { streakBefore } = today;
    return {
      kept: {
        goals: new Map(),
        streakBefore,
        met: answered,
        days: daysNow(today, new Map(), streakBefore, plan, false),
      },
    };
  }
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;

  const read = await supabase
    .from("study_goals")
    .select("day, goal, finished, met")
    .eq("user_id", session.userId)
    .lte("day", date)
    .order("day", { ascending: false })
    .limit(grassWindow)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const goals = new Map<string, DayGoal>();
  for (const row of read.data as unknown[]) {
    const goal = parseGoal(row);
    if (!goal) return { failure: "unreadable" };
    goals.set(goal.day, goal);
  }
  // Newest first, as read.
  const latest = goals.values().next().value;
  const kept = (streakBefore = today.streakBefore) => {
    const met = goals.get(date)?.met ?? false;
    const days = daysNow(today, goals, streakBefore, plan, met);
    return { kept: { goals, streakBefore, met, days } };
  };

  const changed: DayGoal[] = [];
  if (answered) {
    const goal = goalOf(date, plan.done.size, leftOf(plan));
    const stored = goals.get(date);
    if (
      !stored ||
      stored.goal !== goal.goal ||
      stored.finished !== goal.finished ||
      (goal.met && !stored.met)
    ) {
      changed.push(goal);
    }
  } else {
    const read = await supabase
      .from("reviews")
      .select("reviewed_at")
      .eq("user_id", session.userId)
      .lt("reviewed_at", new Date(day.start).toISOString())
      .order("reviewed_at", { ascending: false })
      .limit(1)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs));
    if (read.error) return { failure: classifyFailure(read.error, read.status) };
    const last: unknown = read.data[0];
    // Before the first answer there is no streak to keep.
    if (last === undefined) return kept();
    const at = parseTime(field(last, "reviewed_at"));
    if (at === null) return { failure: "unreadable" };
    let start = studyDayEnd(studyDayStart(at, timeZone), timeZone);
    while (start < day.start) {
      const past = studyDateOf(start, timeZone);
      if (past >= firstGoalDay && (!latest || past > latest.day)) {
        const held = await heldCard(supabase, today, cards, start);
        if (typeof held !== "boolean") return held;
        if (held) break;
        changed.push(restDay(past));
      }
      start = studyDayEnd(start, timeZone);
    }
  }
  if (changed.length === 0) return kept();
  const now = Date.now();
  const write = await supabase
    .rpc("save_study_goals", { goals: changed.map((goal) => goalRow(goal, now)) })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (write.error) return { failure: classifyFailure(write.error, write.status) };
  for (const goal of changed) {
    goals.set(goal.day, { ...goal, met: goal.met || (goals.get(goal.day)?.met ?? false) });
  }
  if (answered) return kept();
  // The days kept now held no card, so the streak before them goes on over them.
  const before = await readStreakBefore(supabase, day.start, timeZone);
  return "failure" in before ? before : kept(before.streak);
}

/**
 * The days in a row met up to today, and how each day of the week [today] read stands by [goals]:
 * [streakBefore] today, and today once it is met, already or as its [plan] says.
 */
export function daysNow(
  { day, timeZone, answers, week, studied }: Today,
  goals: ReadonlyMap<string, DayGoal>,
  streakBefore: number,
  plan: DayPlan<unknown>,
  met: boolean,
): CountedDays {
  const date = studyDateOf(day.start, timeZone);
  const answered = answers.length > 0;
  const now = todayState(plan, answered, met);
  // A day whose goal is not kept is met by its first answer.
  const counts = now === "met" || (answered && date < firstGoalDay);
  const before = grassBefore(goals, studied, date);
  const grass = grassWith(before, now);
  return {
    streak: streakBefore + (counts ? 1 : 0),
    grass,
    grew: grass > before,
    week: week.map(({ date: at, cards }, index) => ({
      date: at,
      state:
        index === week.length - 1
          ? now
          : dayStateOf(goals.get(dateAfter(date, index + 1 - week.length)), cards > 0),
    })),
  };
}

/** Whether the goal of the study day holding now is kept. */
export async function keepsToday(): Promise<boolean> {
  const timeZone = await readTimeZone();
  return studyDateOf(studyDayStart(Date.now(), timeZone), timeZone) >= firstGoalDay;
}

/**
 * Keeps today's goal as the answers stored now leave it, for an answer given after the day its
 * session opened in or one that came with no goal. Returns the streak, its week and what today
 * has left then, or why it could not.
 */
export async function keepToday(): Promise<{ days: CountedToday } | { failure: LibraryFailure }> {
  const [whole, today, engine] = await Promise.all([
    readDeckList(),
    readToday({ streak: true, week: true }),
    readyServerEngine(),
  ]);
  if ("failure" in whole) return whole;
  if ("failure" in today) return today;
  if ("failure" in engine) return engine;
  const { answers, states, day, load } = today.today;
  const { cards } = whole.library;
  const plan = dayPlanOf(cards, states, day, answers);
  const kept = await keepGoals(today.today, cards, plan);
  if ("failure" in kept) return kept;
  const { review, fresh } = countDay(plan, states);
  const left = { cards: review + fresh, minutes: sessionMinutes(review, fresh, load.pace) };
  return { days: { ...kept.kept.days, left } };
}

/**
 * Whether the study day starting at [start], with no answer in it or since, had a card for the
 * user: one due before it ended, of which a day takes one at least, or a new one it had room for.
 */
async function heldCard(
  supabase: Awaited<ReturnType<typeof createClient>>,
  { states, dailyMinutes, model, timeZone }: Today,
  cards: readonly { id: CardId; createdAt: number }[],
  start: number,
): Promise<boolean | { failure: ServerFailure | "unreadable" }> {
  const end = studyDayEnd(start, timeZone);
  const there = cards.filter((card) => card.createdAt < end);
  if (there.some(({ id }) => (states[id]?.due ?? Infinity) < end)) return true;
  if (!there.some(({ id }) => !states[id])) return false;
  const room = await newCardsOn(supabase, start, timeZone, dailyMinutes, model);
  return "failure" in room ? room : room.cards > 0;
}
