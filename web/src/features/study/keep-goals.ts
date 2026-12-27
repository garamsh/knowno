import "server-only";

import type { CardId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { studyDateOf, studyDayEnd, studyDayStart } from "./queue";
import { newCardsOn, type Today } from "./read-today";
import { type DayGoal, firstGoalDay, goalOf, goalRow, restDay } from "./study-goals";
import { type DayPlan, leftOf } from "./today-list";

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
 * Returns why it could not, or null.
 */
export async function keepGoals(
  today: Today,
  cards: readonly { id: CardId; createdAt: number }[],
  plan: DayPlan<unknown>,
): Promise<ServerFailure | "unreadable" | null> {
  const { day, timeZone } = today;
  const date = studyDateOf(day.start, timeZone);
  if (date < firstGoalDay) return null;
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session.failure;

  const read = await supabase
    .from("study_goals")
    .select("day, goal, finished, met")
    .eq("user_id", session.userId)
    .lte("day", date)
    .order("day", { ascending: false })
    .limit(1)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return classifyFailure(read.error, read.status);
  const row: unknown = read.data[0];
  const latest = row === undefined ? null : parseGoal(row);
  if (row !== undefined && !latest) return "unreadable";

  const changed: DayGoal[] = [];
  if (today.answers.length > 0) {
    const goal = goalOf(date, plan.done.size, leftOf(plan));
    const kept = latest?.day === date ? latest : null;
    if (
      !kept ||
      kept.goal !== goal.goal ||
      kept.finished !== goal.finished ||
      (goal.met && !kept.met)
    ) {
      changed.push(goal);
    }
  } else {
    const answered = await supabase
      .from("reviews")
      .select("reviewed_at")
      .eq("user_id", session.userId)
      .lt("reviewed_at", new Date(day.start).toISOString())
      .order("reviewed_at", { ascending: false })
      .limit(1)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs));
    if (answered.error) return classifyFailure(answered.error, answered.status);
    const last: unknown = answered.data[0];
    // Before the first answer there is no streak to keep.
    if (last === undefined) return null;
    const at = parseTime(field(last, "reviewed_at"));
    if (at === null) return "unreadable";
    let start = studyDayEnd(studyDayStart(at, timeZone), timeZone);
    while (start < day.start) {
      const past = studyDateOf(start, timeZone);
      if (past >= firstGoalDay && (!latest || past > latest.day)) {
        const held = await heldCard(supabase, today, cards, start);
        if (typeof held !== "boolean") return held.failure;
        if (held) break;
        changed.push(restDay(past));
      }
      start = studyDayEnd(start, timeZone);
    }
  }
  if (changed.length === 0) return null;
  const now = Date.now();
  const write = await supabase
    .rpc("save_study_goals", { goals: changed.map((goal) => goalRow(goal, now)) })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  return write.error ? classifyFailure(write.error, write.status) : null;
}

/**
 * Whether the study day starting at [start], with no answer in it or since, had a card for the
 * user: one due before it ended, of which a day takes one at least, or a new one it had room for.
 */
async function heldCard(
  supabase: Awaited<ReturnType<typeof createClient>>,
  { states, dailyMinutes, timeZone }: Today,
  cards: readonly { id: CardId; createdAt: number }[],
  start: number,
): Promise<boolean | { failure: ServerFailure | "unreadable" }> {
  const end = studyDayEnd(start, timeZone);
  const there = cards.filter((card) => card.createdAt < end);
  if (there.some(({ id }) => (states[id]?.due ?? Infinity) < end)) return true;
  if (!there.some(({ id }) => !states[id])) return false;
  const room = await newCardsOn(supabase, start, timeZone, dailyMinutes);
  return "failure" in room ? room : room.cards > 0;
}

function parseGoal(row: unknown): DayGoal | null {
  const day = field(row, "day");
  const goal = field(row, "goal");
  const finished = field(row, "finished");
  const met = field(row, "met");
  return typeof day === "string" &&
    typeof goal === "number" &&
    typeof finished === "number" &&
    typeof met === "boolean"
    ? { day, goal, finished, met }
    : null;
}
