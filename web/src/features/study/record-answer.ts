"use server";

import { parseCardId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import {
  type RecordedAnswer,
  type SessionReview,
  writeFailureMessages,
  type WriteResult,
} from "./answer-write";
import { type FoldedAnswer, foldStates } from "./engine-server";
import type { CardState } from "./queue";

/**
 * Stores an answer or a toggle as the phone's sync would push it: an answer inserts its review,
 * a toggle moves its review's rating where the server's edit is older, and either then upserts
 * the card's state. The insert ignores a review already stored, so a retried write is safe. A
 * card answered elsewhere since the session read it gets the state of all its answers.
 * Each row is the signed-in user's, edited at the write's time; the server sets its revision.
 * Once both are stored it returns the server's time then, which pages read before it compare.
 */
export async function recordAnswer(input: RecordedAnswer): Promise<WriteResult> {
  // The argument crossed the network, whatever its declared type.
  const answer = parseAnswer(input);
  if (!answer) return refuse("failed", "the answer is malformed");

  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return refuse(session.failure, "no verified session");
  const { userId } = session;

  const { review } = answer;
  const editedAt = iso(answer.editedAt);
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

  const merged = await stateOverStored(supabase, userId, answer);
  if ("message" in merged) return merged;
  const { state } = merged;
  const stateWrite = await supabase
    .from("card_states")
    .upsert(
      {
        user_id: userId,
        card_id: answer.cardId,
        stability: state.stability,
        difficulty: state.difficulty,
        last_review: iso(state.lastReview),
        due: iso(state.due),
        updated_at: editedAt,
      },
      { onConflict: "user_id,card_id" },
    )
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (stateWrite.error) {
    return refuse(classifyFailure(stateWrite.error, stateWrite.status), stateWrite.error.code);
  }
  return { saved: true, savedAt: Date.now() };
}

/**
 * [answer]'s state, unless the card has a review stored after its `before` that its `history`
 * does not name: then the engine's state over every review stored since, in the order given.
 */
async function stateOverStored(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
  answer: RecordedAnswer,
): Promise<{ state: CardState } | Refusal> {
  const { before } = answer;
  const reviews = supabase
    .from("reviews")
    .select("id, rating, reviewed_at, fuzz_factor")
    .eq("user_id", userId)
    .eq("card_id", answer.cardId);
  // A state's times are whole seconds, so the review that made it falls within that second.
  const read = await (before ? reviews.gte("reviewed_at", iso(before.lastReview + 1000)) : reviews)
    .order("reviewed_at")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return refuse(classifyFailure(read.error, read.status), read.error.code);
  if (read.data.every((row) => answer.history.includes(row.id as string))) {
    return { state: answer.state };
  }
  const stored: FoldedAnswer[] = [];
  for (const row of read.data) {
    const reviewedAt = parseTime(field(row, "reviewed_at"));
    const fuzzFactor = field(row, "fuzz_factor");
    if (reviewedAt === null || (fuzzFactor !== null && typeof fuzzFactor !== "number")) {
      return refuse("failed", "a stored review is unreadable");
    }
    stored.push({ know: field(row, "rating") === "good", reviewedAt, fuzzFactor });
  }
  const folded = await foldStates(stored, before);
  if ("error" in folded) return refuse("failed", `the engine refused: ${folded.error.kind}`);
  return { state: folded.states.at(-1) ?? answer.state };
}

type Refusal = Extract<WriteResult, { saved: false }>;

function refuse(failure: ServerFailure, detail: string): Refusal {
  console.error(`recordAnswer: ${failure}: ${detail}`);
  return { saved: false, message: writeFailureMessages[failure] };
}

function rating(review: SessionReview): "good" | "again" {
  return review.answer === "know" ? "good" : "again";
}

function iso(milliseconds: number): string {
  return new Date(milliseconds).toISOString();
}

function parseAnswer(input: unknown): RecordedAnswer | null {
  const cardId = parseCardId(field(input, "cardId"));
  const review = parseReview(field(input, "review"));
  const change = field(input, "change");
  const state = parseState(field(input, "state"));
  const storedBefore = field(input, "before");
  const before = storedBefore === null ? null : parseState(storedBefore);
  const history = field(input, "history");
  const editedAt = field(input, "editedAt");
  if (!cardId || !review || !state || !isTime(editedAt)) return null;
  if (change !== "answer" && change !== "toggle") return null;
  if (storedBefore !== null && !before) return null;
  if (!Array.isArray(history) || !history.every((id) => typeof id === "string")) return null;
  return { cardId, review, change, state, before, history, editedAt };
}

function parseReview(value: unknown): SessionReview | null {
  const id = field(value, "id");
  const answer = field(value, "answer");
  const reviewedAt = field(value, "reviewedAt");
  const durationMs = field(value, "durationMs");
  const fuzzFactor = field(value, "fuzzFactor");
  if (typeof id !== "string" || (answer !== "know" && answer !== "dontKnow")) return null;
  if (!isTime(reviewedAt) || !isTime(durationMs)) return null;
  if (typeof fuzzFactor !== "number" || !(fuzzFactor >= 0 && fuzzFactor < 1)) return null;
  return { id, answer, reviewedAt, durationMs, fuzzFactor };
}

function parseState(value: unknown): CardState | null {
  const stability = field(value, "stability");
  const difficulty = field(value, "difficulty");
  const lastReview = field(value, "lastReview");
  const due = field(value, "due");
  if (typeof stability !== "number" || !Number.isFinite(stability)) return null;
  if (typeof difficulty !== "number" || !Number.isFinite(difficulty)) return null;
  if (!isTime(lastReview) || !isTime(due)) return null;
  return { stability, difficulty, lastReview, due };
}

/** A whole, non-negative number of milliseconds. */
function isTime(value: unknown): value is number {
  return typeof value === "number" && Number.isSafeInteger(value) && value >= 0;
}
