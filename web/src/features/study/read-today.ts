import "server-only";

import { cookies } from "next/headers";

import type { CardId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";
import { parseTimeZone, timeZoneCookie } from "./time-zone";

import type { Answer } from "./answer-write";
import { readCardStates, readModels } from "./card-memories";
import { leastGoalDays } from "./daily-goal";
import {
  type FuzzedReviewRecord,
  type ModelChange,
  readyServerEngine,
  scheduleOf,
  toMilliseconds,
  toSeconds,
} from "./engine-server";
import {
  answerCapMs,
  type CardStates,
  defaultDailyMinutes,
  type StudyDay,
  studyDateOf,
  studyDay,
  studyDayEnd,
  studyDayStart,
  studyDayWindow,
} from "./queue";
import { readStudyTime, type StudyTime } from "./read-study-time";
import { type StudyDayCount, studyDayCounts } from "./stats";
import { parseGoal } from "./study-days";
import { type DayGoal, firstGoalDay } from "./study-goals";
import {
  dailyNewCards,
  dailyReviews,
  type DayLoad,
  dayLoad,
  type StudyDayTotal,
  totalOf,
} from "./study-time";
import type { GivenAnswer, Model } from "./waiting-cards";

/** An answer stored in today's study day. Times are milliseconds since the epoch. */
export type TodayAnswer = {
  cardId: CardId;
  answer: Answer;
  reviewedAt: number;
  durationMs: number;
};

/**
 * Today's study day for the signed-in user: the day, with the new cards it has left, every
 * answer stored in it, across every deck, oldest first, its load, and the stored state of
 * every reviewed card. `readAt` is the time before the reads, so an answer stored by then is in
 * them. With [streak], also how many study days in a
 * row before today were met; with [week], the cards of each of the last seven study days,
 * counted as 기록 counts them. The day is read in the zone the browser names in its cookie, or
 * `fallbackTimeZone` without one.
 */
export type Today = {
  day: StudyDay;
  answers: TodayAnswer[];
  /** Every answer stored to each card answered in the day, in the order given. */
  history: Partial<Record<CardId, GivenAnswer[]>>;
  /** The day as it stood when it started, at the user's pace. */
  load: DayLoad;
  /**
   * The latest `studyDayWindow` study days, oldest first, today's the last once it holds an answer:
   * what tomorrow is counted from.
   */
  days: StudyDayTotal[];
  /** The latest `studyDayWindow` study days before today: what today's goal is counted from. */
  daysBefore: StudyDayTotal[];
  /**
   * The latest goals stored that hold a card, newest first: today's, once it has one, and those of
   * the `leastGoalDays` days before it. None while no goal is kept.
   */
  goals: DayGoal[];
  /**
   * The distinct cards answered on each day of `goals` before today kept short of its goal, which
   * what it finished does not tell (ADR 0389).
   */
  drawnOnShort: ReadonlyMap<string, number>;
  /** When each card answered today with an earlier answer was due as the day started. */
  before: Partial<Record<CardId, { due: number }>>;
  /** The cards first answered today, across every deck, which today's new cards include. */
  startedToday: number;
  states: CardStates;
  /** The model the account runs now. */
  model: Model;
  readAt: number;
  streakBefore: number;
  /** The distinct cards answered on each of the last `weekDays` study days, today's last; empty without [week]. */
  week: StudyDayCount[];
  /** The date of every study day with an answer; empty without [week]. */
  studied: ReadonlySet<string>;
  /** The picked study time the day is counted from, or null where the time does not count it. */
  studyTime: StudyTime | null;
  /** The time zone the day is read in. */
  timeZone: string;
};

/** A [TodayAnswer] with the id of its row. */
type StoredAnswer = TodayAnswer & { id: string };

/** How many study days 홈's week card shows, today's included. */
export const weekDays = 7;

/** How many card ids one request filters on, so its URL stays short. */
const idsPerRequest = 100;

/** The time zone the browser names in its cookie, or `fallbackTimeZone`. */
export async function readTimeZone(): Promise<string> {
  return parseTimeZone(
    (await cookies()).getAll().find((cookie) => cookie.name === timeZoneCookie)?.value,
  );
}

/** Reads [Today], or a server failure, or `unreadable` for a row this version cannot read. */
export async function readToday(
  options: { streak?: boolean; week?: boolean; dailyMinutes?: number } = {},
): Promise<{ today: Today } | { failure: ServerFailure | "unreadable" }> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  const timeZone = await readTimeZone();
  const { dailyMinutes = defaultDailyMinutes } = options;
  const now = Date.now();
  const start = studyDayStart(now, timeZone);
  const reviews = (columns: string, counted: boolean) =>
    supabase
      .from("reviews")
      .select(columns, counted ? { count: "exact" } : {})
      .eq("user_id", session.userId);

  const [read, before, states, window, goals, week, ran, time] = await Promise.all([
    selectAll((from, to, counted) =>
      reviews("id, card_id, rating, reviewed_at, duration_ms", counted)
        .gte("reviewed_at", new Date(start).toISOString())
        .order("id")
        .range(from, to)
        .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
    ),
    options.streak ? readStreakBefore(supabase, start, timeZone) : { streak: 0 },
    readCardStates(supabase, session.userId),
    readStudyDays(supabase, start, timeZone),
    readLatestGoals(supabase, session.userId, studyDateOf(start, timeZone)),
    options.week ? readWeek(supabase, now, timeZone) : { week: [], studied: new Set<string>() },
    readModels(supabase, session.userId),
    readStudyTime(supabase, session.userId, start, timeZone),
  ]);
  if ("failure" in read) return read;
  if ("failure" in before) return before;
  if ("failure" in states) return states;
  if ("failure" in window) return window;
  if ("failure" in goals) return goals;
  if ("failure" in week) return week;
  if ("failure" in ran) return ran;
  if ("failure" in time) return time;
  const short = await readDrawn(supabase, session.userId, goals.goals, start, timeZone);
  if ("failure" in short) return short;
  const answers: StoredAnswer[] = [];
  for (const row of read.rows) {
    const answer = parseAnswer(row);
    if (!answer) return { failure: "unreadable" };
    answers.push(answer);
  }
  // Of two at one time, the lower id first, as every client takes them.
  answers.sort((a, b) => a.reviewedAt - b.reviewedAt || (a.id < b.id ? -1 : 1));

  // A card answered today is new today unless it was also answered before.
  const ids = [...new Set(answers.map((answer) => answer.cardId))];
  const chunks: CardId[][] = [];
  for (let at = 0; at < ids.length; at += idsPerRequest) {
    chunks.push(ids.slice(at, at + idsPerRequest));
  }
  const earlier = await Promise.all(
    chunks.map((chunk) =>
      selectAll((from, to, counted) =>
        reviews("id, card_id, rating, reviewed_at, duration_ms, fuzz_factor", counted)
          .lt("reviewed_at", new Date(start).toISOString())
          .in("card_id", chunk)
          .order("id")
          .range(from, to)
          .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
      ),
    ),
  );
  // The latest answer before today of each card answered today that has one.
  const lastBefore = new Map<CardId, number>();
  const answersBefore: StoredAnswer[] = [];
  const recordsBefore = new Map<CardId, (FuzzedReviewRecord & { id: string })[]>();
  for (const chunk of earlier) {
    if ("failure" in chunk) return chunk;
    for (const row of chunk.rows) {
      const answer = parseAnswer(row);
      if (!answer) return { failure: "unreadable" };
      const { cardId, reviewedAt } = answer;
      answersBefore.push(answer);
      const factor = field(row, "fuzz_factor");
      if (factor !== null && typeof factor !== "number") return { failure: "unreadable" };
      const records = recordsBefore.get(cardId) ?? [];
      records.push({
        id: answer.id,
        answer: answer.answer,
        at: toSeconds(reviewedAt),
        fuzzFactor: factor,
      });
      recordsBefore.set(cardId, records);
      lastBefore.set(cardId, Math.max(lastBefore.get(cardId) ?? reviewedAt, reviewedAt));
    }
  }
  answersBefore.sort((a, b) => a.reviewedAt - b.reviewedAt || (a.id < b.id ? -1 : 1));
  const history: Partial<Record<CardId, GivenAnswer[]>> = {};
  for (const { cardId, answer, reviewedAt } of [...answersBefore, ...answers]) {
    (history[cardId] ??= []).push({ answer, at: reviewedAt });
  }
  const firstToday = new Map<CardId, number>();
  for (const answer of answers) {
    if (!firstToday.has(answer.cardId)) firstToday.set(answer.cardId, answer.reviewedAt);
  }
  const firstAnswers = [...firstToday].flatMap(([cardId, at]) =>
    lastBefore.has(cardId) ? [] : [{ cardId, at }],
  );
  const { reviewed, due } = reviewsAtStart(states.states, firstToday, lastBefore, start, timeZone);
  const dueBefore = await statesBefore(recordsBefore, ran.models, start);
  if ("failure" in dueBefore) return dueBefore;
  const model = ran.models.at(-1)?.model ?? "fsrs7";
  const load = dayLoad(window.days, reviewed.length + due.length, model);
  const taken = dailyReviews(load, dailyMinutes);
  const day = studyDay(now, firstAnswers, timeZone, dailyNewCards(load, dailyMinutes), {
    extraReviews: reviewed.slice(taken),
    waiting: due.slice(Math.max(0, taken - reviewed.length)),
  });
  return {
    today: {
      day,
      answers,
      history,
      load,
      days: (answers.length === 0
        ? window.days
        : [...window.days, totalOf(answers, new Set(lastBefore.keys()))]
      ).slice(-studyDayWindow),
      daysBefore: window.days,
      goals: goals.goals,
      drawnOnShort: short.drawn,
      before: dueBefore.before,
      startedToday: firstAnswers.length,
      states: states.states,
      model,
      readAt: now,
      streakBefore: before.streak,
      week: week.week,
      studied: week.studied,
      studyTime: time.study,
      timeZone,
    },
  };
}

/**
 * The reviews due in the study day starting at [start] as they stood when it started, so answering
 * during it does not change them: `reviewed`, the cards answered in it, in the order of
 * [firstToday], that had an answer before it, in [lastBefore]; and `due`, the cards due before it
 * ends that were not answered in it, earliest due first, a tie broken by the card's id as on every
 * client.
 */
function reviewsAtStart(
  states: CardStates,
  firstToday: ReadonlyMap<CardId, number>,
  lastBefore: ReadonlyMap<CardId, number>,
  start: number,
  timeZone: string,
): { reviewed: CardId[]; due: CardId[] } {
  const end = studyDayEnd(start, timeZone);
  const due: { cardId: CardId; at: number }[] = [];
  for (const [id, state] of Object.entries(states)) {
    const cardId = id as CardId;
    if (state && !firstToday.has(cardId) && state.due < end) due.push({ cardId, at: state.due });
  }
  due.sort((a, b) => a.at - b.at || (a.cardId < b.cardId ? -1 : 1));
  return {
    reviewed: [...firstToday.keys()].filter((cardId) => lastBefore.has(cardId)),
    due: due.map(({ cardId }) => cardId),
  };
}

/**
 * When each card of [records], its answers before the day that starts at [start], was due then, as
 * the engine computes it again under [models]: the stored state holds the day's answers too. A card
 * whose answers the engine refuses is taken as due at [start].
 */
async function statesBefore(
  records: ReadonlyMap<CardId, (FuzzedReviewRecord & { id: string })[]>,
  models: ModelChange[],
  start: number,
): Promise<{ before: Today["before"] } | { failure: ServerFailure }> {
  const before: Today["before"] = {};
  if (records.size === 0) return { before };
  const engine = await readyServerEngine();
  if ("failure" in engine) return engine;
  for (const [cardId, answers] of records) {
    answers.sort((a, b) => Number(a.at - b.at) || (a.id < b.id ? -1 : 1));
    const scheduled = scheduleOf(answers, models);
    const schedule = "error" in scheduled ? null : scheduled.schedule;
    before[cardId] = { due: schedule ? toMilliseconds(schedule.due) : start };
  }
  return { before };
}

/**
 * The latest `studyDayWindow` study days before [start], oldest first, which the server's
 * `study_days_before` reads in one request, each answer counted up to `answerCapMs`. A server from
 * before ADR 0335 counts no missed cards.
 */
export async function readStudyDays(
  supabase: Awaited<ReturnType<typeof createClient>>,
  start: number,
  timeZone: string,
): Promise<{ days: StudyDayTotal[] } | { failure: ServerFailure | "unreadable" }> {
  const read = await supabase
    .rpc("study_days_before", {
      time_zone: timeZone,
      before: new Date(start).toISOString(),
      days: studyDayWindow,
      cap_ms: answerCapMs,
    })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const rows: unknown = read.data;
  if (!Array.isArray(rows)) return { failure: "unreadable" };
  const days: StudyDayTotal[] = [];
  for (const row of rows) {
    const reviewMs = count(field(row, "review_ms"));
    const reviews = count(field(row, "reviews"));
    const firstMs = count(field(row, "first_ms"));
    const firstAnswers = count(field(row, "first_answers"));
    const reviewCards = count(field(row, "review_cards"));
    if (
      reviewMs === null ||
      reviews === null ||
      firstMs === null ||
      firstAnswers === null ||
      reviewCards === null
    ) {
      return { failure: "unreadable" };
    }
    days.push({
      reviewMs,
      reviews,
      firstMs,
      firstAnswers,
      reviewCards,
      firstMisses: count(field(row, "first_misses")),
      reviewMisses: count(field(row, "review_misses")),
    });
  }
  return { days };
}

/** The goals [Today] holds, [date] being today's. */
async function readLatestGoals(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
  date: string,
): Promise<{ goals: DayGoal[] } | { failure: ServerFailure | "unreadable" }> {
  if (date < firstGoalDay) return { goals: [] };
  const read = await supabase
    .from("study_goals")
    .select("day, goal, finished, met")
    .eq("user_id", userId)
    .lte("day", date)
    .gt("goal", 0)
    .order("day", { ascending: false })
    .limit(leastGoalDays + 1)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const goals: DayGoal[] = [];
  for (const row of read.data as unknown[]) {
    const goal = parseGoal(row);
    if (!goal) return { failure: "unreadable" };
    goals.push(goal);
  }
  return { goals };
}

/**
 * How many distinct cards were answered on each of [goals]' days before the one starting at
 * [start] that holds more than it finished: none is read while no day does.
 */
async function readDrawn(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
  goals: readonly DayGoal[],
  start: number,
  timeZone: string,
): Promise<{ drawn: Map<string, number> } | { failure: ServerFailure }> {
  const today = studyDateOf(start, timeZone);
  const short = goals.filter((goal) => goal.day < today && goal.finished < goal.goal);
  if (short.length === 0) return { drawn: new Map() };
  const oldest = short.reduce((first, { day }) => (day < first ? day : first), today);
  let from = start;
  while (studyDateOf(from, timeZone) > oldest) from = studyDayStart(from - 1, timeZone);
  const read = await selectAll((first, to, counted) =>
    supabase
      .from("reviews")
      .select("card_id, reviewed_at", counted ? { count: "exact" } : {})
      .eq("user_id", userId)
      .gte("reviewed_at", new Date(from).toISOString())
      .lt("reviewed_at", new Date(start).toISOString())
      .order("id")
      .range(first, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const cards = new Map(short.map(({ day }) => [day, new Set<unknown>()]));
  for (const row of read.rows) {
    const at = parseTime(field(row, "reviewed_at"));
    if (at === null) continue;
    cards.get(studyDateOf(studyDayStart(at, timeZone), timeZone))?.add(field(row, "card_id"));
  }
  return { drawn: new Map([...cards].map(([day, ids]) => [day, ids.size])) };
}

/** [value] when it is a whole number at least zero, or null. */
function count(value: unknown): number | null {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 ? value : null;
}

/**
 * The last `weekDays` of `studyDayCounts` at [now], from the study days `study_record_days`
 * groups as 기록 reads them, so the two agree.
 */
async function readWeek(
  supabase: Awaited<ReturnType<typeof createClient>>,
  now: number,
  timeZone: string,
): Promise<
  { week: StudyDayCount[]; studied: Set<string> } | { failure: ServerFailure | "unreadable" }
> {
  const read = await supabase
    .rpc("study_record_days", { time_zone: timeZone, before: new Date(now).toISOString() })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const rows: unknown = read.data;
  if (!Array.isArray(rows)) return { failure: "unreadable" };
  const days = [];
  for (const row of rows) {
    const dayStart = parseTime(field(row, "day_start"));
    const cards = count(field(row, "cards"));
    if (dayStart === null || cards === null) return { failure: "unreadable" };
    days.push({ dayStart, cards, reviews: 0, known: 0 });
  }
  return {
    week: studyDayCounts(days, now, timeZone).slice(-weekDays),
    studied: new Set(days.map(({ dayStart }) => studyDateOf(dayStart, timeZone))),
  };
}

/**
 * How many study days in a row were met up to the day before [start], which the server's
 * `study_streak_before` counts in one request.
 */
export async function readStreakBefore(
  supabase: Awaited<ReturnType<typeof createClient>>,
  start: number,
  timeZone: string,
): Promise<{ streak: number } | { failure: ServerFailure | "unreadable" }> {
  const counted = await supabase
    .rpc("study_streak_before", { time_zone: timeZone, before: new Date(start).toISOString() })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (counted.error) return { failure: classifyFailure(counted.error, counted.status) };
  const streak: unknown = counted.data;
  if (typeof streak !== "number" || !Number.isInteger(streak) || streak < 0) {
    return { failure: "unreadable" };
  }
  return { streak };
}

function parseAnswer(row: unknown): StoredAnswer | null {
  const id = field(row, "id");
  const cardId = field(row, "card_id");
  const rating = field(row, "rating");
  const reviewedAt = parseTime(field(row, "reviewed_at"));
  const durationMs = field(row, "duration_ms");
  if (
    typeof id !== "string" ||
    typeof cardId !== "string" ||
    reviewedAt === null ||
    typeof durationMs !== "number"
  ) {
    return null;
  }
  const answer = rating === "good" ? "know" : rating === "again" ? "dontKnow" : null;
  if (!answer) return null;
  return { id, cardId: cardId as CardId, answer, reviewedAt, durationMs };
}
