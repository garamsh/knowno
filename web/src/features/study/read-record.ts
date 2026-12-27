import "server-only";

import { cookies } from "next/headers";

import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { parseAnswers, readModels, stateOf } from "./card-memories";
import {
  type FuzzedReviewRecord,
  readyServerEngine,
  type ModelChange,
  recallAt,
  scheduleOf,
  toSeconds,
} from "./engine-server";
import { type CardState, studyDateOf, studyDayStart } from "./queue";
import {
  retentionIn,
  masteredByWeek,
  masteredWeeks,
  type RecallBands,
  recallBands,
  type RecordDay,
  type StudyDayCount,
  studyDayCounts,
} from "./stats";
import { bestStreakOf, dayStates, parseGoal, streakOf } from "./study-days";
import { parseTimeZone, timeZoneCookie } from "./time-zone";

const day = 86_400_000;

/**
 * What the 기록 page shows, read at [now] in [timeZone] (ADR 0037, ADR 0047): every study day
 * with an answer, the recall bands of the decks' cards now, the mastered cards at the end of each
 * of the last eight weeks, the last twelve weeks of study days, and the current and best streaks.
 */
export type StudyRecord = {
  now: number;
  timeZone: string;
  days: RecordDay[];
  recall: RecallBands;
  mastered: number[];
  studyDays: StudyDayCount[];
  streak: number;
  bestStreak: number;
};

/**
 * Reads the signed-in user's [StudyRecord] in requests sent together, `study_record_days`,
 * `study_record_memories`, the days' goals and the account's models, and computes each card's memory and past due
 * times from its answers through the engine on the server, so no stored memory has to be fresh; or
 * a server failure, or `unreadable` for a row this version cannot read. A card whose answers the
 * engine refuses is left out of the recall and the mastered cards. The day is read in the zone the
 * browser names in its cookie, or `fallbackTimeZone`.
 */
export async function readRecord(): Promise<
  { record: StudyRecord } | { failure: ServerFailure | "unreadable" }
> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  const timeZone = parseTimeZone(
    (await cookies()).getAll().find((cookie) => cookie.name === timeZoneCookie)?.value,
  );
  const now = Date.now();
  const [daysRead, cardsRead, goalsRead, ran, engine] = await Promise.all([
    supabase
      .rpc("study_record_days", { time_zone: timeZone, before: new Date(now).toISOString() })
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
    selectAll((from, to, counted) =>
      supabase
        .rpc("study_record_memories", {}, counted ? { count: "exact" } : {})
        .order("card_id")
        .range(from, to)
        .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
    ),
    selectAll((from, to, counted) =>
      supabase
        .from("study_goals")
        .select("day, goal, finished, met", counted ? { count: "exact" } : {})
        .eq("user_id", session.userId)
        .order("day")
        .range(from, to)
        .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
    ),
    readModels(supabase, session.userId),
    readyServerEngine(),
  ]);
  if (daysRead.error) return { failure: classifyFailure(daysRead.error, daysRead.status) };
  if ("failure" in cardsRead) return cardsRead;
  if ("failure" in goalsRead) return goalsRead;
  if ("failure" in ran) return ran;
  if ("failure" in engine) return engine;
  const days = parseRows(daysRead.data, parseDay);
  const cards = parseRows(cardsRead.rows, parseAnswers);
  const goals = parseRows(goalsRead.rows, parseGoal);
  if (!days || !cards || !goals) return { failure: "unreadable" };

  const recalls: number[] = [];
  const histories: CardState[][] = [];
  for (const answers of cards) {
    const history = historyOf(answers, ran.models, now);
    if (!history) continue;
    recalls.push(history.recall);
    histories.push(history.states);
  }
  const today = studyDateOf(studyDayStart(now, timeZone), timeZone);
  const answered = days.map(({ dayStart }) => studyDateOf(dayStart, timeZone));
  const first = [today, answered[0] ?? today, goals[0]?.day ?? today].sort()[0] ?? today;
  const states = dayStates(
    new Map(goals.map((goal) => [goal.day, goal])),
    new Set(answered),
    first,
    today,
  );
  return {
    record: {
      now,
      timeZone,
      days,
      recall: recallBands(recalls),
      mastered: masteredByWeek(histories, now, timeZone),
      studyDays: studyDayCounts(days, now, timeZone),
      streak: streakOf(states),
      bestStreak: bestStreakOf(states),
    },
  };
}

/** Each of [rows] parsed by [parse], or null when they are not an array or one does not parse. */
function parseRows<T>(rows: unknown, parse: (row: unknown) => T | null): T[] | null {
  if (!Array.isArray(rows)) return null;
  const parsed: T[] = [];
  for (const row of rows) {
    const value = parse(row);
    if (value === null) return null;
    parsed.push(value);
  }
  return parsed;
}

function parseDay(row: unknown): RecordDay | null {
  const dayStart = parseTime(field(row, "day_start"));
  const cards = count(field(row, "cards"));
  const reviews = count(field(row, "reviews"));
  const known = count(field(row, "known"));
  if (dayStart === null || cards === null || reviews === null || known === null) return null;
  if (known > reviews) return null;
  return { dayStart, cards, reviews, known };
}

/**
 * The recall at [now] of a card with [answers], and its state after each of them that some week of
 * `masteredByWeek` ends with, or null where the engine refuses them.
 */
function historyOf(
  answers: FuzzedReviewRecord[],
  models: ModelChange[],
  now: number,
): { recall: number; states: CardState[] } | null {
  const states: CardState[] = [];
  let recall: ReturnType<typeof recallAt> | null = null;
  // Every week of the chart ends after this, so an answer followed by another before it is passed.
  const chart = toSeconds(now - masteredWeeks * 7 * day);
  for (let count = 1; count <= answers.length; count += 1) {
    const next = answers[count];
    if (next && next.at < chart) continue;
    const scheduled = scheduleOf(answers.slice(0, count), models);
    if ("error" in scheduled || !scheduled.schedule) return null;
    states.push(stateOf(scheduled.schedule));
    if (count === answers.length) recall = recallAt(scheduled.schedule.memory, now);
  }
  return recall && "recall" in recall ? { recall: recall.recall, states } : null;
}

/** [value] when it is a whole number at least zero, or null. */
function count(value: unknown): number | null {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 ? value : null;
}

/**
 * The signed-in user's study days with a scheduled review over the last 30 study days, for the
 * 오늘 page's retention card, and every study day as read, which its last seven days count: one
 * request, `study_record_days`, and no engine; or a server failure, or `unreadable` for a row this
 * version cannot read.
 */
export async function readRecentRetention(): Promise<
  | { days: RecordDay[]; studyDays: RecordDay[]; timeZone: string }
  | { failure: ServerFailure | "unreadable" }
> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  const timeZone = parseTimeZone(
    (await cookies()).getAll().find((cookie) => cookie.name === timeZoneCookie)?.value,
  );
  const now = Date.now();
  const read = await supabase
    .rpc("study_record_days", { time_zone: timeZone, before: new Date(now).toISOString() })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const days = parseRows(read.data, parseDay);
  if (!days) return { failure: "unreadable" };
  return { days: retentionIn(days, "month", now, timeZone), studyDays: days, timeZone };
}
