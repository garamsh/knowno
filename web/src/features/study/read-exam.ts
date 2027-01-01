import "server-only";

import { readMyPlan } from "@/features/account";
import { type DeckId, parseDeckId } from "@/features/decks";
import { requestTimeoutMs } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { examDaysLeft } from "./exam-cards";
import type { ExamToday } from "./exam-today";
import { readLiveDecks } from "./exam-source";
import { studyDayStart } from "./queue";
import { readStudyDays, readTimeZone, type Today } from "./read-today";

// Exam mode as the server keeps it (ADR 0372).

/** The exam that is on: its day, as `2027-01-31`, and its notes, those deleted since left out. */
export type Exam = { date: string; deckIds: DeckId[] };

/**
 * Whether exam mode is open to the signed-in user: where it is not, or it cannot be asked, nothing
 * of it shows.
 */
export async function readExamOpen(): Promise<boolean> {
  const supabase = await createClient();
  if ("failure" in (await readUserId(supabase))) return false;
  const open = await supabase
    .rpc("exam_mode_open")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  return !open.error && open.data === true;
}

/**
 * The signed-in user's exam that is on: one saved, whose day has not passed and which has a live
 * note, of a user with a plan above Free, exam mode being open. Null otherwise, and where any of
 * it cannot be read.
 */
export async function readExam(): Promise<Exam | null> {
  const on = await readExamOn(await readTimeZone());
  return on && { date: on.date, deckIds: on.deckIds };
}

/**
 * The exam that is on as the study day [today] counts it, or null where none is on: with it, the
 * study days before the day it was saved, which its size stands on (ADR 0376). Where those cannot
 * be read, none is on.
 */
export async function readExamToday(today: Today): Promise<ExamToday | null> {
  const { day, timeZone } = today;
  const on = await readExamOn(timeZone);
  if (!on) return null;
  const saved = studyDayStart(on.savedAt, timeZone);
  let savedDays = today.daysBefore;
  if (saved < day.start) {
    const read = await readStudyDays(await createClient(), saved, timeZone);
    if ("failure" in read) return null;
    savedDays = read.days;
  }
  return {
    deckIds: on.deckIds,
    daysLeft: examDaysLeft(on.date, day.start, timeZone),
    savedDaysLeft: examDaysLeft(on.date, saved, timeZone),
    savedDays,
  };
}

/** [readExam]'s exam in [timeZone], with the time it was saved. */
async function readExamOn(timeZone: string): Promise<(Exam & { savedAt: number }) | null> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return null;
  const read = await supabase
    .from("exams")
    .select("exam_date, deck_ids, updated_at")
    .eq("user_id", session.userId)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return null;
  const row: unknown = read.data[0];
  const date = field(row, "exam_date");
  const ids = field(row, "deck_ids");
  const savedAt = parseTime(field(row, "updated_at"));
  if (typeof date !== "string" || !Array.isArray(ids) || savedAt === null) return null;
  if (examDaysLeft(date, studyDayStart(Date.now(), timeZone), timeZone) < 0) return null;
  // Asked only of a user with an exam saved, so a day without one costs one read.
  const [open, plan] = await Promise.all([readExamOpen(), readMyPlan()]);
  const paid = plan !== null && (plan.plan !== "free" || plan.source !== "none");
  if (!open || !paid) return null;
  const live = await readLiveDecks(
    supabase,
    ids.flatMap((id) => parseDeckId(id) ?? []),
  );
  return "failure" in live || live.deckIds.length === 0
    ? null
    : { date, deckIds: live.deckIds, savedAt };
}
