"use server";

import { parseCardId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import {
  type AnswerWrite,
  type SessionReview,
  writeFailureMessages,
  type WriteResult,
} from "./answer-write";
import { refreshMemory } from "./card-memories";
import { keepsToday, keepToday } from "./keep-goals";
import type { CountedToday } from "./study-days";
import { type DayGoal, goalRow } from "./study-goals";

/**
 * Stores an answer or a toggle as the phone's sync would push it: an answer inserts its review,
 * a toggle moves its review's rating where the server's edit is older. The insert ignores a
 * review already stored, so a retried write is safe. The card's memory is then computed from every
 * answer stored for it; the answer counts as saved without it, since the next page that reads the
 * memories computes it again. Beside the memory goes the state installed apps read (ADR 0287).
 * The day's goal, which the answer changed, is stored first: a phone that read the answer without
 * it would take the day for one that was met (ADR 0331). Neither is stored twice by a retry. An
 * answer that comes with none, or after the day its session opened in, has today's counted and stored
 * after it; the next page that reads the day stores it where that fails.
 * Each row is the signed-in user's, edited at the write's time; the server sets its revision.
 * It returns the server's time then, which pages read before it compare.
 *
 * A tab opened before ADR 0287 also sends the state it computed, which is not read.
 */
export async function recordAnswer(input: AnswerWrite): Promise<WriteResult> {
  // The argument crossed the network, whatever its declared type.
  const answer = parseAnswer(input);
  if (!answer) return refuse("failed", "the answer is malformed");

  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return refuse(session.failure, "no verified session");
  const { userId } = session;

  const { review } = answer;
  const editedAt = iso(answer.editedAt);
  if (answer.goal) {
    const goalWrite = await supabase
      .rpc("save_study_goals", { goals: [goalRow(answer.goal, answer.editedAt)] })
      .abortSignal(AbortSignal.timeout(requestTimeoutMs));
    if (goalWrite.error) {
      return refuse(classifyFailure(goalWrite.error, goalWrite.status), goalWrite.error.code);
    }
  }
  const reviews = supabase.from("reviews");
  const reviewWrite =
    answer.change === "answer"
      ? await reviews
          .upsert(
            {
              id: review.id,
              user_id: userId,
              card_id: answer.cardId,
              rating: rating(review),
              reviewed_at: iso(review.reviewedAt),
              duration_ms: review.durationMs,
              fuzz_factor: review.fuzzFactor,
              updated_at: editedAt,
            },
            { onConflict: "id", ignoreDuplicates: true },
          )
          .abortSignal(AbortSignal.timeout(requestTimeoutMs))
      : await reviews
          .update({ rating: rating(review), updated_at: editedAt })
          .eq("id", review.id)
          .lt("updated_at", editedAt)
          .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (reviewWrite.error) {
    return refuse(classifyFailure(reviewWrite.error, reviewWrite.status), reviewWrite.error.code);
  }
  await refreshMemory(supabase, userId, answer.cardId);
  let days: CountedToday | undefined;
  if (answer.dayOver || (!answer.goal && (await keepsToday()))) {
    const kept = await keepToday();
    if ("days" in kept) days = kept.days;
    else console.error(`recordAnswer: today's goal was not kept: ${kept.failure}`);
  }
  return { saved: true, savedAt: Date.now(), ...(days && { days }) };
}

function refuse(failure: ServerFailure, detail: string): WriteResult {
  console.error(`recordAnswer: ${failure}: ${detail}`);
  return { saved: false, message: writeFailureMessages[failure] };
}

function rating(review: SessionReview): "good" | "again" {
  return review.answer === "know" ? "good" : "again";
}

function iso(milliseconds: number): string {
  return new Date(milliseconds).toISOString();
}

function parseAnswer(input: unknown): AnswerWrite | null {
  const cardId = parseCardId(field(input, "cardId"));
  const review = parseReview(field(input, "review"));
  const change = field(input, "change");
  const editedAt = field(input, "editedAt");
  // A tab opened before ADR 0331 sends none.
  const sent = field(input, "goal");
  const goal = sent === undefined ? undefined : parseGoal(sent);
  if (goal === null) return null;
  if (!cardId || !review || !isWhole(editedAt)) return null;
  if (change !== "answer" && change !== "toggle") return null;
  const dayOver = field(input, "dayOver") === true;
  return { cardId, review, change, editedAt, ...(goal && { goal }), ...(dayOver && { dayOver }) };
}

function parseGoal(value: unknown): DayGoal | null {
  const day = field(value, "day");
  const goal = field(value, "goal");
  const finished = field(value, "finished");
  const met = field(value, "met");
  if (typeof day !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return null;
  if (!isWhole(goal) || !isWhole(finished) || finished > goal || typeof met !== "boolean") {
    return null;
  }
  return { day, goal, finished, met };
}

function parseReview(value: unknown): SessionReview | null {
  const id = field(value, "id");
  const answer = field(value, "answer");
  const reviewedAt = field(value, "reviewedAt");
  const durationMs = field(value, "durationMs");
  const fuzzFactor = field(value, "fuzzFactor");
  if (typeof id !== "string" || (answer !== "know" && answer !== "dontKnow")) return null;
  if (!isWhole(reviewedAt) || !isWhole(durationMs)) return null;
  if (typeof fuzzFactor !== "number" || !(fuzzFactor >= 0 && fuzzFactor < 1)) return null;
  return { id, answer, reviewedAt, durationMs, fuzzFactor };
}

/** A whole number of milliseconds or of cards, zero at least. */
function isWhole(value: unknown): value is number {
  return typeof value === "number" && Number.isSafeInteger(value) && value >= 0;
}
