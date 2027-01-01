import "server-only";

import { readMyPlan } from "@/features/account";
import { type DeckId, parseDeckId } from "@/features/decks";
import { requestTimeoutMs } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { examDaysLeft } from "./exam-cards";
import { readLiveDecks } from "./exam-source";
import { studyDayStart } from "./queue";
import { readTimeZone } from "./read-today";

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
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return null;
  const [read, open, plan, timeZone] = await Promise.all([
    supabase
      .from("exams")
      .select("exam_date, deck_ids")
      .eq("user_id", session.userId)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
    readExamOpen(),
    readMyPlan(),
    readTimeZone(),
  ]);
  const paid = plan !== null && (plan.plan !== "free" || plan.source !== "none");
  if (read.error || !open || !paid) return null;
  const row: unknown = read.data[0];
  const date = field(row, "exam_date");
  const ids = field(row, "deck_ids");
  if (typeof date !== "string" || !Array.isArray(ids)) return null;
  if (examDaysLeft(date, studyDayStart(Date.now(), timeZone), timeZone) < 0) return null;
  const live = await readLiveDecks(
    supabase,
    ids.flatMap((id) => parseDeckId(id) ?? []),
  );
  return "failure" in live || live.deckIds.length === 0 ? null : { date, deckIds: live.deckIds };
}
