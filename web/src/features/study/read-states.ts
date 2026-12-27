import "server-only";

import type { CardId } from "@/features/decks";
import { requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import type { CardState, CardStates } from "./queue";

/**
 * The stored state of every card the signed-in user has reviewed, filtered on the user as
 * the deck reads are, leaving out deleted cards, whose states stay stored until they are purged;
 * or a server failure, or `unreadable` for a row this version cannot read.
 */
export async function readCardStates(): Promise<
  { states: CardStates } | { failure: ServerFailure | "unreadable" }
> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("card_states")
      .select(
        "card_id, stability, difficulty, last_review, due, cards!inner(deleted_at)",
        counted ? { count: "exact" } : {},
      )
      .eq("user_id", session.userId)
      .is("cards.deleted_at", null)
      .order("card_id")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const states: CardStates = {};
  for (const row of read.rows) {
    const cardId = field(row, "card_id");
    const state = parseState(row);
    if (typeof cardId !== "string" || !state) return { failure: "unreadable" };
    states[cardId as CardId] = state;
  }
  return { states };
}

function parseState(row: unknown): CardState | null {
  const stability = field(row, "stability");
  const difficulty = field(row, "difficulty");
  const lastReview = parseTime(field(row, "last_review"));
  const due = parseTime(field(row, "due"));
  if (typeof stability !== "number" || typeof difficulty !== "number") return null;
  if (lastReview === null || due === null) return null;
  return { stability, difficulty, lastReview, due };
}
