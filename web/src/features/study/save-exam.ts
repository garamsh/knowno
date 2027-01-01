"use server";

import type { ServerFailure } from "@/supabase/failure";

import type { ExamPlan } from "./exam-goal";

/** Turns exam mode on, or changes it: the exam's day, as `2027-01-31`, and its notes. */
export async function saveExam(
  _date: string,
  _deckIds: readonly string[],
): Promise<{ saved: true } | { saved: false; failure: ServerFailure }> {
  return Promise.resolve({ saved: false, failure: "failed" });
}

/** Turns exam mode off. */
export async function endExam(): Promise<
  { saved: true } | { saved: false; failure: ServerFailure }
> {
  return Promise.resolve({ saved: false, failure: "failed" });
}

/** The plan an exam on [date] over [deckIds] would have, were it saved today. */
export async function previewExam(
  _date: string,
  _deckIds: readonly string[],
): Promise<{ plan: ExamPlan } | { failure: ServerFailure | "unreadable" }> {
  return Promise.resolve({ failure: "failed" });
}
