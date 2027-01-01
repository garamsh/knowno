import "server-only";

import type { DeckId } from "@/features/decks";

// Exam mode as the server keeps it (ADR 0372).

/** The exam that is on: its day, as `2027-01-31`, and its notes, those deleted since left out. */
export type Exam = { date: string; deckIds: DeckId[] };

/** Whether exam mode is open to the signed-in user: where it is not, nothing of it shows. */
export async function readExamOpen(): Promise<boolean> {
  return Promise.resolve(false);
}

/** The signed-in user's exam that is on, or null. */
export async function readExam(): Promise<Exam | null> {
  return Promise.resolve(null);
}
