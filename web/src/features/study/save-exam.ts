"use server";

import { refresh } from "next/cache";

import { type DeckId, parseDeckId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { examCardsOf, examDaysLeft } from "./exam-cards";
import { type ExamPlan, examPlanOf } from "./exam-goal";
import { readCardIds, readLiveDecks } from "./exam-source";
import { readToday } from "./read-today";

type Saved = { saved: true } | { saved: false; failure: ServerFailure };

/** Turns exam mode on, or changes it: the exam's day, as `2027-01-31`, and its notes. */
export async function saveExam(date: string, deckIds: readonly string[]): Promise<Saved> {
  const exam = parseExam(date, deckIds);
  if (!exam) return { saved: false, failure: "rejected" };
  return write(exam.date, exam.deckIds);
}

/** Turns exam mode off. */
export async function endExam(): Promise<Saved> {
  return write(null, []);
}

/** The plan an exam on [date] over [deckIds] would have, were it saved today. */
export async function previewExam(
  date: string,
  deckIds: readonly string[],
): Promise<{ plan: ExamPlan } | { failure: ServerFailure | "unreadable" }> {
  const exam = parseExam(date, deckIds);
  if (!exam) return { failure: "rejected" };
  const supabase = await createClient();
  const [read, live] = await Promise.all([readToday(), readLiveDecks(supabase, exam.deckIds)]);
  if ("failure" in read) return read;
  if ("failure" in live) return live;
  const cards = await readCardIds(supabase, live.deckIds);
  if ("failure" in cards) return cards;
  const { day, states, history, daysBefore, model, timeZone } = read.today;
  return {
    plan: examPlanOf(daysBefore, {
      daysLeft: Math.max(0, examDaysLeft(exam.date, day.start, timeZone)),
      cards: examCardsOf(cards.cardIds, { states, history, start: day.start, timeZone }),
      model,
    }),
  };
}

/** [date] and [deckIds] as a server action takes them, or null where either is not one. */
function parseExam(date: unknown, deckIds: unknown): { date: string; deckIds: DeckId[] } | null {
  if (typeof date !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return null;
  if (Number.isNaN(Date.parse(date)) || !Array.isArray(deckIds)) return null;
  const ids = deckIds.flatMap((id) => parseDeckId(id) ?? []);
  if (ids.length === 0 || ids.length !== deckIds.length) return null;
  return { date, deckIds: ids };
}

/** Stores the signed-in user's exam, or its turning off for a null [date], as of now. */
async function write(date: string | null, deckIds: readonly DeckId[]): Promise<Saved> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return { saved: false, failure: session.failure };
  const saved = await supabase
    .rpc("save_exam", {
      exam_date: date,
      deck_ids: deckIds,
      updated_at: new Date().toISOString(),
    })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (saved.error) return { saved: false, failure: classifyFailure(saved.error, saved.status) };
  refresh();
  return { saved: true };
}
