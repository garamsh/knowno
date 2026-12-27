"use server";

import { type Card, parseCardId, parseDeckId } from "./library";
import { readLibrary } from "./read-library";

/** The signed-in user's card [cardId] of the note [deckId], or null where it cannot be read. */
export async function readStoredCard(deckId: string, cardId: string): Promise<Card | null> {
  const deck = parseDeckId(deckId);
  const id = parseCardId(cardId);
  if (!deck || !id) return null;
  const read = await readLibrary([deck]);
  if ("failure" in read) return null;
  return read.library.cards.find((card) => card.id === id) ?? null;
}
