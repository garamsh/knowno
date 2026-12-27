import "server-only";

import { type CardId, type LibraryFailure, readDeckList } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { readyServerEngine } from "./engine-server";
import { studyDateOf, studyDayEnd, studyDayStart } from "./queue";
import {
  newCardsOn,
  readStreakBefore,
  readTimeZone,
  readToday,
  type Today,
  weekDays,
} from "./read-today";
import { parseGoal } from "./study-days";
import { type DayGoal, firstGoalDay, goalOf, goalRow, restDay } from "./study-goals";
import { type DayPlan, dayPlanOf, leftOf } from "./today-list";

/** What the goals kept say of the days up to today. */
export type KeptDays = {
  /** The latest goals kept, of `weekDays` days at least where as many are, by day. */
  goals: ReadonlyMap<string, DayGoal>;
  /** How many days in a row were met up to the day before today. */
  streakBefore: number;
  /** Whether today was met at any time. */
  met: boolean;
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
    return { kept: { goals: new Map(), streakBefore: today.streakBefore, met: answered } };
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
    .limit(weekDays)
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
  const kept = (streakBefore = today.streakBefore) => ({
    kept: { goals, streakBefore, met: goals.get(date)?.met ?? false },
  });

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
 * Keeps today's goal as the answers stored now leave it, for an answer that came with none: one given
 * too long after the day its session opened in (`stillFinishes`). Returns why it could not, or null.
 */
export async function keepToday(): Promise<LibraryFailure | null> {
  const timeZone = await readTimeZone();
  if (studyDateOf(studyDayStart(Date.now(), timeZone), timeZone) < firstGoalDay) return null;
  const [whole, today, engine] = await Promise.all([
    readDeckList(),
    readToday(),
    readyServerEngine(),
  ]);
  if ("failure" in whole) return whole.failure;
  if ("failure" in today) return today.failure;
  if ("failure" in engine) return engine.failure;
  const { answers, states, day } = today.today;
  if (answers.length === 0) return null;
  const { cards } = whole.library;
  const kept = await keepGoals(today.today, cards, dayPlanOf(cards, states, day, answers));
  return "failure" in kept ? kept.failure : null;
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
