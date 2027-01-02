import "server-only";

import type { CardId } from "@/features/decks";
import { requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import type { Answer } from "./answer-write";

/**
 * The latest answer to each reviewed card of the signed-in user, which `knownCardsOf` reads: one
 * answer a card, as the card's answers order them, in one request per page of cards.
 */
export async function readLatestAnswers(): Promise<
  | { latest: Map<CardId, { answer: Answer; at: number }> }
  | { failure: ServerFailure | "unreadable" }
> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  const answersOf = { referencedTable: "cards.reviews" };
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("card_memories")
      .select(
        "card_id, cards!inner(reviews(rating, reviewed_at))",
        counted ? { count: "exact" } : {},
      )
      .eq("user_id", session.userId)
      .order("card_id")
      .order("reviewed_at", { ...answersOf, ascending: false })
      .order("id", { ...answersOf, ascending: false })
      .limit(1, answersOf)
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const latest = new Map<CardId, { answer: Answer; at: number }>();
  for (const row of read.rows) {
    const cardId = field(row, "card_id");
    const reviews = field(field(row, "cards"), "reviews");
    if (typeof cardId !== "string" || !Array.isArray(reviews)) return { failure: "unreadable" };
    const review: unknown = reviews[0];
    if (review === undefined) continue;
    const rating = field(review, "rating");
    const at = parseTime(field(review, "reviewed_at"));
    if ((rating !== "good" && rating !== "again") || at === null) return { failure: "unreadable" };
    latest.set(cardId as CardId, { answer: rating === "good" ? "know" : "dontKnow", at });
  }
  return { latest };
}
