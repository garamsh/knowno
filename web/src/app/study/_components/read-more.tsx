"use server";

import { parseDeckId, readDeckList, readLibrary } from "@/features/decks";
import {
  type CardsPage,
  examOrderOf,
  readExamToday,
  readToday,
  readyServerEngine,
  statesOf,
  upcomingPage,
} from "@/features/study";

import { studyCards } from "./study-cards";

/**
 * The next cards to study of the decks [named], past those the page holds, [held], or null where
 * they cannot be read.
 */
export async function readMoreCards(named: string[], held: string[]): Promise<CardsPage | null> {
  // The arguments crossed the network, whatever their declared types.
  if (!Array.isArray(named) || !Array.isArray(held)) return null;
  const decks = named.flatMap((id) => parseDeckId(id) ?? []);
  const [read, today, engine] = await Promise.all([
    readLibrary(decks),
    readToday(),
    readyServerEngine(),
  ]);
  if ("failure" in read || "failure" in today || "failure" in engine) return null;
  const { states, day, answers, readAt, timeZone } = today.today;
  const exam = await readExamToday(today.today);
  let ordering = null;
  if (exam) {
    const whole = await readDeckList();
    if ("failure" in whole) return null;
    if (whole.library.decks.every(({ id }) => decks.includes(id))) {
      ordering = examOrderOf(exam, day.end, timeZone);
    }
  }
  const page = upcomingPage(
    studyCards(read.library.cards),
    states,
    day,
    answers,
    readAt,
    new Set(held),
    0,
    ordering,
  );
  const rest = [...page.fresh, ...page.early];
  return {
    due: page.due,
    rest,
    before: statesOf(states, [...page.due, ...rest]),
    unsent: page.unsent,
    unsentDue: page.unsentDue,
  };
}
