import type { CardId } from "@/features/decks";

import type { Answer } from "./answer-write";

/**
 * The distinct cards of a study day, as app/lib/study/src/day_count.dart counts them: those drawn,
 * answered at all, and those finished, answered "안다" at least once (ADR 0389).
 */
export type DayCount = { drawn: Set<CardId>; finished: Set<CardId> };

export function dayCountOf(answers: Iterable<{ cardId: CardId; answer: Answer }>): DayCount {
  const drawn = new Set<CardId>();
  const finished = new Set<CardId>();
  for (const { cardId, answer } of answers) {
    drawn.add(cardId);
    if (answer === "know") finished.add(cardId);
  }
  return { drawn, finished };
}

/**
 * Those of [cards] the user knows in the study day from [start] to [end] (ADR 0392), as
 * `knownCardsOf` counts them in app/lib/study/src/day_count.dart: the latest answer to each is
 * "안다", given in the day or with the card [due] after it. A new card has no answer; a card due by
 * [end] and not answered in the day is to be asked again.
 */
export function knownCardsOf(
  cards: Iterable<CardId>,
  {
    latest,
    due,
    start,
    end,
  }: {
    latest: ReadonlyMap<CardId, { answer: Answer; at: number }>;
    due: Partial<Record<CardId, { due: number }>>;
    start: number;
    end: number;
  },
): Set<CardId> {
  const known = new Set<CardId>();
  for (const card of cards) {
    const last = latest.get(card);
    if (last?.answer !== "know") continue;
    if (last.at >= start || (due[card]?.due ?? start) >= end) known.add(card);
  }
  return known;
}

/**
 * Whether a session takes only the cards still missed: the day has drawn its goal's cards without
 * finishing it, and the goal was not [filled] before.
 */
export function holdsMissed({
  drawn,
  finished,
  goal,
  filled,
}: {
  drawn: number;
  finished: number;
  goal: number;
  filled: boolean;
}): boolean {
  return !filled && goal > 0 && drawn >= goal && finished < goal;
}
