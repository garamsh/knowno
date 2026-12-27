/**
 * What the user has added of a conversation's drafts (ADR 0302). No client says so with a message: a
 * card added keeps the id its draft gave it, so the user's own cards are asked for those ids.
 */

import { SupabaseError } from "../_shared/auth.ts";
import {
  type Deck,
  readCards,
  readDeck,
  type Store,
} from "../_shared/store.ts";
import { cardOf } from "../_shared/tools.ts";
import type { Proposal } from "./tools.ts";

/** Where a draft's cards went: the note, and each card there as it is now, by its id. */
export type Added = {
  readonly deck: Deck;
  readonly cards: ReadonlyMap<string, Record<string, unknown>>;
};

/** How many ids one read asks for, which keeps its address within a proxy's 8 KB line. */
const IDS = 100;

/**
 * What was added of each draft of new cards among [proposals], by the draft's id, one of which no
 * live card is left aside. Nothing is known while the cards cannot be read.
 */
export async function whatWasAdded(
  proposals: readonly Proposal[],
  store: Store,
): Promise<ReadonlyMap<string, Added>> {
  const idsOf = (draft: Proposal) =>
    draft.groups.flatMap((group) => group.cards.map(({ id }) => id));
  const drafts = proposals.filter((one) => one.kind === "cards");
  const ids = [...new Set(drafts.flatMap(idsOf))];
  try {
    const pages = await Promise.all(
      Array.from(
        { length: Math.ceil(ids.length / IDS) },
        (_, page) => readCards(store, ids.slice(page * IDS, (page + 1) * IDS)),
      ),
    );
    const stored = new Map(pages.flat().map((card) => [card.id, card]));
    const decks = new Map(
      (await Promise.all(
        [...new Set([...stored.values()].map((card) => card.deck_id))].map((
          id,
        ) => readDeck(store, id)),
      )).flatMap((deck): [string, Deck][] =>
        deck === null ? [] : [[deck.id, deck]]
      ),
    );
    return new Map(drafts.flatMap((draft): [string, Added][] => {
      const cards = idsOf(draft).flatMap((id) => stored.get(id) ?? []);
      const deck = decks.get(cards[0]?.deck_id ?? "");
      return deck === undefined ? [] : [[draft.id, {
        deck,
        cards: new Map(cards.map((card) => [card.id, cardOf(card)])),
      }]];
    }));
  } catch (error) {
    if (error instanceof SupabaseError) return new Map();
    throw error;
  }
}
