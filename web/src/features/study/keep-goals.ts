import "server-only";

import { after } from "next/server";

import { type LibraryFailure, readDeckList } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { type DayProgress, readDayProgress } from "./day-progress";
import { readyServerEngine } from "./engine-server";
import { studyDateOf, studyDayEnd, studyDayStart } from "./queue";
import { readExamToday } from "./read-exam";
import { readStreakBefore, readTimeZone, readToday, type Today } from "./read-today";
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
import {
  countedGoal,
  type DayGoal,
  firstGoalDay,
  goalRow,
  mergeDayGoals,
  restDay,
  sameGoal,
} from "./study-goals";
import { sessionMinutes } from "./study-time";
import { countDay, dayPlanOf } from "./today-list";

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

/** How many study days back a day not met is counted again from its answers, as the phone's. */
const settledDays = 14;

/**
 * Keeps the study days' goals a page's read shows to have changed apart from an answer, as the
 * phone keeps them (ADR 0331). [progress] is where today stands over every deck.
 *
 * - Today's, once it has an answer: a card added or deleted since, or an answer after 04:00 in a
 *   session of the day before, changes it.
 * - Before today's first answer, each day since the last with an answer or a goal, as one that held
 *   no card, up to the first with a review due, which was missed. A new card waiting misses no day.
 *   No memory changes without an answer, so each such day is counted from the memories as they stand.
 * - Once the response is sent, a past day not met whose answers come to more than was kept of it
 *   (`countDaysAgain`), so the next read counts it.
 *
 * Returns what the goals then say, or why it could not.
 */
export async function keepGoals(
  today: Today,
  progress: DayProgress,
): Promise<{ kept: KeptDays } | { failure: ServerFailure | "unreadable" }> {
  const { day, timeZone } = today;
  const date = studyDateOf(day.start, timeZone);
  const answered = today.answers.length > 0;
  // A day whose goal is not kept is met once it reaches today's goal.
  if (date < firstGoalDay) {
    const { streakBefore } = today;
    return {
      kept: {
        goals: new Map(),
        streakBefore,
        met: progress.met,
        days: daysNow(today, new Map(), streakBefore, progress),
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
  const from = dateAfter(date, -settledDays);
  const open = [...goals.values()].filter(
    (goal) => !goal.met && goal.goal > 0 && goal.day >= from && goal.day < date,
  );
  if (open.length > 0) {
    after(() => countDaysAgain(supabase, session.userId, open, day.start, timeZone));
  }
  // Newest first, as read.
  const latest = goals.values().next().value;
  const kept = (streakBefore = today.streakBefore) => {
    const met = goals.get(date)?.met === true || progress.met;
    const days = daysNow(today, goals, streakBefore, progress);
    return { kept: { goals, streakBefore, met, days } };
  };

  const changed: DayGoal[] = [];
  if (answered) {
    const goal = countedGoal(date, progress.goal, progress.finished, progress.met);
    const stored = goals.get(date);
    if (!stored || !sameGoal(stored, mergeDayGoals(stored, goal))) changed.push(goal);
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
        const end = studyDayEnd(start, timeZone);
        if (Object.values(today.states).some((state) => state && state.due < end)) break;
        changed.push(restDay(past));
      }
      start = studyDayEnd(start, timeZone);
    }
  }
  if (changed.length === 0) return kept();
  const now = Date.now();
  const write = await supabase
    .rpc("save_day_goals", { goals: changed.map((goal) => goalRow(goal, now)) })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (write.error) return { failure: classifyFailure(write.error, write.status) };
  for (const goal of changed) {
    const stored = goals.get(goal.day);
    goals.set(goal.day, stored ? mergeDayGoals(stored, goal) : goal);
  }
  if (answered) return kept();
  // The days kept now held no card, so the streak before them goes on over them.
  const before = await readStreakBefore(supabase, day.start, timeZone);
  return "failure" in before ? before : kept(before.streak);
}

/**
 * Counts each of the [open] days, not met and before the one starting at [today], again from the
 * distinct cards answered in it, and keeps it where they come to more, met once they reach its
 * goal: two devices studied it between them, or an older build that kept no goal. A failure is
 * logged, and the next page that reads the day tries again.
 */
async function countDaysAgain(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
  open: readonly DayGoal[],
  today: number,
  timeZone: string,
): Promise<void> {
  const oldest = open.reduce((first, { day }) => (day < first ? day : first), "9999");
  let start = today;
  while (studyDateOf(start, timeZone) > oldest) start = studyDayStart(start - 1, timeZone);
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("reviews")
      .select("card_id, reviewed_at", counted ? { count: "exact" } : {})
      .eq("user_id", userId)
      .gte("reviewed_at", new Date(start).toISOString())
      .lt("reviewed_at", new Date(today).toISOString())
      .order("id")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) {
    console.error(`keepGoals: the days not met were not read: ${read.failure}`);
    return;
  }
  const answered = new Map(open.map(({ day }) => [day, new Set<unknown>()]));
  for (const row of read.rows) {
    const at = parseTime(field(row, "reviewed_at"));
    if (at === null) continue;
    answered.get(studyDateOf(studyDayStart(at, timeZone), timeZone))?.add(field(row, "card_id"));
  }
  const now = Date.now();
  const more = open.flatMap((kept) => {
    const cards = answered.get(kept.day)?.size ?? 0;
    const counted = countedGoal(kept.day, kept.goal, cards, cards >= kept.goal);
    return sameGoal(kept, mergeDayGoals(kept, counted)) ? [] : [goalRow(counted, now)];
  });
  if (more.length === 0) return;
  const write = await supabase
    .rpc("save_day_goals", { goals: more })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (write.error) {
    const failure = classifyFailure(write.error, write.status);
    console.error(`keepGoals: the days counted again were not kept: ${failure}`);
  }
}

/**
 * The days in a row met up to today, and how each day of the week [today] read stands by [goals]:
 * [streakBefore] today, and today once it is met, as stored or as its [progress] says.
 */
export function daysNow(
  { day, timeZone, week, studied, load }: Today,
  goals: ReadonlyMap<string, DayGoal>,
  streakBefore: number,
  { goal, finished, met }: DayProgress,
): CountedDays {
  const date = studyDateOf(day.start, timeZone);
  // A day whose goal is not kept shows no part of it, and one with no review due rests until answered.
  const now =
    met || goals.get(date)?.met === true
      ? "met"
      : date >= firstGoalDay
        ? todayState(countedGoal(date, goal, finished, met), false)
        : load.due === 0 && finished === 0
          ? "rest"
          : "missed";
  const before = grassBefore(goals, studied, date);
  const grass = grassWith(before, now);
  return {
    streak: streakBefore + (now === "met" ? 1 : 0),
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
  const exam = await readExamToday(today.today);
  const kept = await keepGoals(today.today, readDayProgress(today.today, cards, exam));
  if ("failure" in kept) return kept;
  const { review, fresh } = countDay(plan, states);
  const left = { cards: review + fresh, minutes: sessionMinutes(review, fresh, load.pace) };
  return { days: { ...kept.kept.days, left } };
}
