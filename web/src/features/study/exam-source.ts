import "server-only";

import type { CardId, DeckId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import type { createClient } from "@/supabase/server";

type Supabase = Awaited<ReturnType<typeof createClient>>;

/** Those of the notes [deckIds] that are not deleted. */
export async function readLiveDecks(
  supabase: Supabase,
  deckIds: readonly DeckId[],
): Promise<{ deckIds: DeckId[] } | { failure: ServerFailure }> {
  const read = await supabase
    .from("decks")
    .select("id")
    .in("id", deckIds)
    .is("deleted_at", null)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const live = new Set((read.data as unknown[]).map((row) => field(row, "id")));
  return { deckIds: deckIds.filter((id) => live.has(id)) };
}

/** The live cards of the notes [deckIds]. */
export async function readCardIds(
  supabase: Supabase,
  deckIds: readonly DeckId[],
): Promise<{ cardIds: CardId[] } | { failure: ServerFailure | "unreadable" }> {
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("cards")
      .select("id", counted ? { count: "exact" } : {})
      .in("deck_id", deckIds)
      .is("deleted_at", null)
      .order("id")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const cardIds: CardId[] = [];
  for (const row of read.rows) {
    const id = field(row, "id");
    if (typeof id !== "string") return { failure: "unreadable" };
    cardIds.push(id as CardId);
  }
  return { cardIds };
}
