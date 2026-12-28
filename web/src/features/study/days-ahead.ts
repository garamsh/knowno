import type { CardId } from "@/features/decks";
import {
  type MemoryParts,
  type Studied,
  studyAhead,
} from "@/design/engine-wasm/knowno_engine_wasm.js";

import { studyDayEnd, studyDayStart, studyDayWindow } from "./queue";
import { dayAfter, habitsOf, type StudyDayTotal } from "./study-time";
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

const minuteMs = 60_000;

/** A reviewed card as the days ahead read it: its memory and when it is due, in milliseconds. */
export type AheadCard = { id: CardId; memory: MemoryParts; due: number };

type Waiting = Pick<AheadCard, "memory" | "due">;

/**
 * The cards each of the `upcomingDays` study days after today is expected to hold, tomorrow's
 * first, across every deck (ADR 0356).
 *
 * Each day is taken as finished: today with the cards it has [left], then every day with the cards
 * `dayAfter` gives it, which is how today's own are counted. A card answered comes back when the
 * engine schedules it, the user missing the share of cards they have missed until now. No card is
 * added.
 *
 * [cards] are the live cards reviewed, [unstarted] the number of those never answered, and [days]
 * the study days of the window, oldest first, today's the last where it [answered] any. The engine
 * must be loaded. A card the engine refuses is thrown, as one it computed the memory of is not.
 */
export function daysAhead({
  cards,
  unstarted,
  left,
  days,
  answered,
  dailyMinutes,
  model,
  now,
  timeZone,
}: {
  cards: readonly AheadCard[];
  unstarted: number;
  left: { reviews: ReadonlySet<CardId>; fresh: number };
  days: readonly StudyDayTotal[];
  answered: boolean;
  dailyMinutes: number;
  model: Model;
  now: number;
  timeZone: string;
}): number[] {
  const habits = habitsOf(days);
  const reviews = { misses: habits.reviewMisses, taken: 0 };
  const news = { misses: habits.newMisses, taken: 0 };
  const studied = [...days];
  // The earliest due first, a tie going to the lower card id, as a day takes them; a card studied
  // ahead goes behind those already due then.
  let waiting: Waiting[] = cards
    .filter(({ id }) => !left.reviews.has(id))
    .sort((a, b) => a.due - b.due || (a.id < b.id ? -1 : 1));

  /**
   * Studies [taken] and [fresh] new cards at [at] in the day that ends at [end], and adds its total
   * to [studied], to today's own with [more].
   */
  const study = (taken: Waiting[], fresh: number, at: number, end: number, more = false) => {
    if (taken.length === 0 && fresh === 0) return;
    const of = (held: (MemoryParts | null)[], kind: typeof reviews): Studied[] => {
      if (held.length === 0) return [];
      const outcome = studyAhead(
        {
          cards: held,
          at: toSeconds(at),
          until: toSeconds(at + dailyMinutes * minuteMs),
          end: toSeconds(end),
          misses: kind.misses,
          before: kind.taken,
        },
        model,
      );
      if ("error" in outcome)
        throw new Error(`the engine refused a day ahead: ${outcome.error.kind}`);
      kind.taken += held.length;
      return outcome.ok;
    };
    const reviewed = of(
      taken.map(({ memory }) => memory),
      reviews,
    );
    const started = of(
      Array.from({ length: fresh }, () => null),
      news,
    );
    const after = [...reviewed, ...started];
    const answers = after.reduce((sum, card) => sum + card.answers, 0);
    const missed = (of: Studied[]) => of.filter((card) => card.missed).length;
    const total: StudyDayTotal = {
      reviewMs: Math.round((answers - fresh) * habits.laterMs),
      reviews: answers - fresh,
      firstMs: Math.round(fresh * habits.firstMs),
      firstAnswers: fresh,
      reviewCards: taken.length,
      firstMisses: missed(started),
      reviewMisses: missed(reviewed),
    };
    const own = more ? studied.pop() : undefined;
    studied.push(own ? sumOf(own, total) : total);
    if (studied.length > studyDayWindow) studied.shift();
    waiting = [
      ...waiting,
      ...after.map(({ memory, due }) => ({ memory, due: Number(due) * 1000 })),
    ].sort((a, b) => a.due - b.due);
  };

  let end = studyDayEnd(studyDayStart(now, timeZone), timeZone);
  study(
    cards.filter(({ id }) => left.reviews.has(id)),
    left.fresh,
    now,
    end,
    answered,
  );
  let unstartedLeft = unstarted - left.fresh;
  const counts: number[] = [];
  while (counts.length < upcomingDays) {
    const start = end;
    end = studyDayEnd(start, timeZone);
    const later = waiting.findIndex(({ due }) => due >= end);
    const day = dayAfter(studied, {
      due: later === -1 ? waiting.length : later,
      unstarted: unstartedLeft,
      dailyMinutes,
      model,
    });
    counts.push(day.reviews + day.fresh);
    const taken = waiting.slice(0, day.reviews);
    waiting = waiting.slice(day.reviews);
    unstartedLeft -= day.fresh;
    study(taken, day.fresh, start + studiedAfterMs, end);
  }
  return counts;
}

function sumOf(a: StudyDayTotal, b: StudyDayTotal): StudyDayTotal {
  // A server that counts no missed cards leaves the day's out whatever the days ahead add.
  const both = (x: number | null, y: number | null) => (x === null || y === null ? null : x + y);
  return {
    reviewMs: a.reviewMs + b.reviewMs,
    reviews: a.reviews + b.reviews,
    firstMs: a.firstMs + b.firstMs,
    firstAnswers: a.firstAnswers + b.firstAnswers,
    reviewCards: a.reviewCards + b.reviewCards,
    firstMisses: both(a.firstMisses, b.firstMisses),
    reviewMisses: both(a.reviewMisses, b.reviewMisses),
  };
}

/** [milliseconds] in the engine's whole seconds, truncated as the phone truncates them. */
function toSeconds(milliseconds: number): bigint {
  return BigInt(Math.trunc(milliseconds / 1000));
}
