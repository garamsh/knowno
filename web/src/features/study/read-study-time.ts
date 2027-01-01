import "server-only";

import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import type { createClient } from "@/supabase/server";

import { studyDateOf, studyDayStart } from "./queue";
import { parseGoal } from "./study-days";
import { type AskDay, defaultStudyMinutes } from "./time-goal";

/** The date after which a user who picked no time has their days counted for an ask. */
const unpickedSince = "2027-01-11";

/** How many of the days studied an ask reads at most. */
const askDays = 14;

/**
 * The picked study time a day is counted from, and the days studied since it was picked and before
 * today, oldest first, which its asks read.
 */
export type StudyTime = { chosen: number; days: AskDay[] };

/**
 * The [StudyTime] of the study day starting at [start], or null where the time does not count days
 * yet, which `exam_mode_open` says, as it does for exam mode (ADR 0381). A failed read is a
 * failure, so no goal of the other rule is kept for the day.
 */
export async function readStudyTime(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
  start: number,
  timeZone: string,
): Promise<{ study: StudyTime | null } | { failure: ServerFailure | "unreadable" }> {
  const open = await supabase
    .rpc("exam_mode_open")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (open.error) return { failure: classifyFailure(open.error, open.status) };
  if (open.data !== true) return { study: null };
  const picked = await supabase
    .from("study_time_choices")
    .select("minutes, updated_at")
    .eq("user_id", userId)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (picked.error) return { failure: classifyFailure(picked.error, picked.status) };
  const row: unknown = picked.data[0];
  let chosen = defaultStudyMinutes;
  let since = unpickedSince;
  if (row !== undefined) {
    const minutes = field(row, "minutes");
    const at = parseTime(field(row, "updated_at"));
    if (typeof minutes !== "number" || at === null) return { failure: "unreadable" };
    chosen = minutes;
    since = studyDateOf(studyDayStart(at, timeZone), timeZone);
  }

  const read = await supabase
    .from("study_goals")
    .select("day, goal, finished, met")
    .eq("user_id", userId)
    .gt("day", since)
    .lt("day", studyDateOf(start, timeZone))
    .gt("goal", 0)
    .order("day", { ascending: false })
    .limit(askDays)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const goals = [];
  for (const row of read.data as unknown[]) {
    const goal = parseGoal(row);
    if (!goal) return { failure: "unreadable" };
    goals.unshift(goal);
  }
  if (goals.length === 0) return { study: { chosen, days: [] } };

  // The goal's row keeps no more cards than the goal, so those answered are counted apart.
  const counted = await supabase
    .rpc("study_record_days", { time_zone: timeZone, before: new Date(start).toISOString() })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (counted.error) return { failure: classifyFailure(counted.error, counted.status) };
  const rows: unknown = counted.data;
  if (!Array.isArray(rows)) return { failure: "unreadable" };
  const cards = new Map<string, number>();
  for (const row of rows) {
    const dayStart = parseTime(field(row, "day_start"));
    const count = field(row, "cards");
    if (dayStart === null || typeof count !== "number") return { failure: "unreadable" };
    cards.set(studyDateOf(dayStart, timeZone), count);
  }
  const days = goals.flatMap(({ day, goal, met }) => {
    const answered = cards.get(day) ?? 0;
    return answered > 0 ? [{ cards: answered, goal, met }] : [];
  });
  return { study: { chosen, days } };
}
