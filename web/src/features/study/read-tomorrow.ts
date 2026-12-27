"use server";

import { readDeckList } from "@/features/decks";

import { newCards } from "./queue";
import { readToday } from "./read-today";
import { tomorrowOf } from "./tomorrow";

/**
 * What the next study day is expected to take over every deck (`tomorrowOf`), as the answers
 * stored by now leave it, or null where it cannot be read.
 */
export async function readTomorrow(): Promise<{ cards: number; minutes: number } | null> {
  const [read, today] = await Promise.all([readDeckList(), readToday()]);
  if ("failure" in read || "failure" in today) return null;
  return tomorrowOf(today.today, newCards(read.library.cards, today.today.states).length);
}
