import type { CardId } from "@/features/decks";
import { type MemoryParts, studyAhead } from "@/design/engine-wasm/knowno_engine_wasm.js";

import { dueCountsOf, reviewGoalOf, usualCards } from "./daily-goal";
import { studyDayEnd, studyDayStart } from "./queue";
import { habitsOf, paceOf, type StudyDayTotal } from "./study-time";
import type { Model } from "./waiting-cards";

// The cards of the days ahead, as app/lib/study/src/days_ahead.dart counts them on the phone; both
// are tested on supabase/fixtures/study-day/ahead.json.

/** How many days after today the count of the cards ahead covers. */
export const upcomingDays = 7;

/**
 * How long after a study day's start its cards are taken to be studied: the middle of the day, in
 * milliseconds.
 */
const studiedAfterMs = 12 * 3_600_000;

/** A reviewed card as the days ahead read it: its memory and when it is due, in milliseconds. */
export type AheadCard = { id: CardId; memory: MemoryParts; due: number };

/**
 * The reviews each of the `upcomingDays` study days after today is expected to hold, tomorrow's
 * first, across every deck (ADR 0366).
 *
 * Each day takes its reviews up to its goal's (`reviewGoalOf`), the earliest due first, by the usual
 * of [days], which stands for the whole week, and leaves the rest to the day after; with no day to
 * tell the usual it takes them all. Today is finished first: the cards of [left] missed in it, then
 * its others up to its goal. A card answered comes back when the engine schedules it, the user
 * missing the share of reviews they have missed until now. No new card is started, and none is added.
 *
 * [cards] are the live cards reviewed, [left] those of them today has left (`dueCards`), [reviewed]
 * how many of those answered today had an answer before it, and [days] the study days of the window
 * before today, oldest first. The engine must be loaded. A card the engine refuses is thrown, as one
 * it computed the memory of is not.
 */
export function daysAhead({
  cards,
  left,
  reviewed,
  days,
  model,
  now,
  timeZone,
}: {
  cards: readonly AheadCard[];
  left: ReadonlySet<CardId>;
  reviewed: number;
  days: readonly StudyDayTotal[];
  model: Model;
  now: number;
  timeZone: string;
}): number[] {
  const misses = habitsOf(days).reviewMisses;
  const { reviewMs } = paceOf(days, model);
  const usual = usualCards(days);
  let current = [...cards];
  let studied = 0;

  /**
   * The cards due before [end], the earliest first, a tie going to the lower card id, so every client
   * takes and misses the same ones.
   */
  const dueBy = (end: number) =>
    current.filter(({ due }) => due < end).sort((a, b) => a.due - b.due || (a.id < b.id ? -1 : 1));

  /** The reviews of the goal of the study day that starts at [start]. */
  const goalOf = (start: number, answered: ReadonlySet<CardId>, reviewed: number) => {
    const states = Object.fromEntries(current.map((card) => [card.id, card]));
    const due = dueCountsOf(states, { start, timeZone, answered, reviewed });
    return usual === null ? due.today : reviewGoalOf(due, usual);
  };

  /**
   * Studies [taken] at [at], for as long as they take at the user's pace, in the day that ends at
   * [end].
   */
  const study = (taken: AheadCard[], at: number, end: number) => {
    if (taken.length === 0) return;
    const outcome = studyAhead(
      {
        cards: taken.map(({ memory }) => memory),
        at: toSeconds(at),
        until: toSeconds(at + taken.length * reviewMs),
        end: toSeconds(end),
        misses,
        before: studied,
      },
      model,
    );
    if ("error" in outcome)
      throw new Error(`the engine refused a day ahead: ${outcome.error.kind}`);
    studied += taken.length;
    const after = new Map(taken.map(({ id }, index) => [id, outcome.ok[index]]));
    current = current.map((card) => {
      const next = after.get(card.id);
      return next ? { ...card, memory: next.memory, due: Number(next.due) * 1000 } : card;
    });
  };

  let start = studyDayStart(now, timeZone);
  let end = studyDayEnd(start, timeZone);
  const answered = new Set(
    cards.flatMap(({ id, memory }) => (memory.lastReview >= toSeconds(start) ? [id] : [])),
  );
  const missed = cards.filter(({ id }) => left.has(id) && answered.has(id));
  const more = Math.max(0, goalOf(start, answered, reviewed) - answered.size);
  study(
    [
      ...missed,
      ...dueBy(end)
        .filter(({ id }) => !answered.has(id))
        .slice(0, more),
    ],
    now,
    end,
  );
  const counts: number[] = [];
  while (counts.length < upcomingDays) {
    start = end;
    end = studyDayEnd(start, timeZone);
    const taken = dueBy(end).slice(0, goalOf(start, new Set(), 0));
    counts.push(taken.length);
    study(taken, start + studiedAfterMs, end);
  }
  return counts;
}

/** [milliseconds] in the engine's whole seconds, truncated as the phone truncates them. */
function toSeconds(milliseconds: number): bigint {
  return BigInt(Math.trunc(milliseconds / 1000));
}
