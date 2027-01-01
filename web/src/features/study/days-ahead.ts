import type { CardId } from "@/features/decks";
import { type MemoryParts, studyAhead } from "@/design/engine-wasm/knowno_engine_wasm.js";

import { dayShares, dueCountsOf, usualCards } from "./daily-goal";
import { examCardsOf } from "./exam-cards";
import type { ExamToday } from "./exam-today";
import { examGoalOf } from "./exam-goal";
import { studyDayEnd, studyDayStart } from "./queue";
import { habitsOf, paceOf, type StudyDayTotal } from "./study-time";
import { timeDayOf } from "./time-goal";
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

/** A card started has no id to be told by, so the order it was started in stands for one. */
const newId = (order: number) => `new ${String(order).padStart(6, "0")}` as CardId;

/**
 * The cards each of the `upcomingDays` study days after today is expected to hold, tomorrow's
 * first, across every deck (ADR 0366, ADR 0371).
 *
 * Each day takes its goal's reviews (`dayShares`), the earliest due first, by the usual of [days],
 * which stands for the whole week, and leaves the rest to the day after; with no day to tell the
 * usual it takes them all. Beside them it starts its goal's new cards while the [unstarted] ones
 * last. Today is finished first: the cards of [left] missed in it, then its others and its new cards
 * up to its goal. A card answered comes back when the engine schedules it, the user missing the share
 * of reviews they have missed until now. No card is added.
 *
 * [cards] are the live cards reviewed, [left] those of them today has left (`dueCards`), [before]
 * when each of those answered today with an earlier answer was due as the day started,
 * [startedToday] the cards first answered today, and [days] the study days of the window before
 * today, oldest first. The engine must be loaded. A card the engine refuses is thrown, as one it
 * computed the memory of is not.
 *
 * With [studyMinutes], each day is the one that time makes (`timeDayOf`, ADR 0381).
 *
 * While [exam] is on, today and each day before the exam's take the exam's goal over the cards of
 * its notes alone (`examGoalOf`), and the exam's day their due ones (ADR 0376).
 */
export function daysAhead({
  cards,
  left,
  before,
  startedToday,
  unstarted,
  days,
  model,
  now,
  timeZone,
  studyMinutes = null,
  exam,
}: {
  cards: readonly AheadCard[];
  left: ReadonlySet<CardId>;
  before: Partial<Record<CardId, { due: number }>>;
  startedToday: number;
  unstarted: number;
  days: readonly StudyDayTotal[];
  model: Model;
  now: number;
  timeZone: string;
  /** The picked time the days are counted from, or null where the time counts none. */
  studyMinutes?: number | null;
  exam?: {
    on: ExamToday;
    /** The live reviewed cards of the exam's notes, and how many of theirs are not started. */
    cards: ReadonlySet<CardId>;
    unstarted: number;
    /** What the exam's goal of today still holds of its reviews and new cards. */
    head: { reviews: number; fresh: number };
  };
}): number[] {
  const misses = habitsOf(days).reviewMisses;
  const pace = paceOf(days, model);
  const { reviewMs, firstMs } = pace;
  const usual = usualCards(days);
  let current = [...cards];
  let studied = 0;
  let begun = 0;

  /**
   * The cards due before [end], the earliest first, a tie going to the lower card id, so every client
   * takes and misses the same ones.
   */
  const dueBy = (end: number) =>
    current.filter(({ due }) => due < end).sort((a, b) => a.due - b.due || (a.id < b.id ? -1 : 1));

  /** The goal of the study day that starts at [start], with [news] cards not started. */
  const goalOf = (
    start: number,
    answered: ReadonlySet<CardId>,
    earlier: Partial<Record<CardId, { due: number }>>,
    news: number,
  ) => {
    const states = Object.fromEntries(current.map((card) => [card.id, card]));
    const due = dueCountsOf(states, { start, timeZone, answered, before: earlier });
    return studyMinutes === null
      ? dayShares(due, usual, news)
      : timeDayOf(studyMinutes, { due, unstarted: news, pace });
  };

  /**
   * Studies [taken] and [fresh] new cards at [at], for as long as they take at the user's pace, in
   * the day that ends at [end].
   */
  const study = (taken: AheadCard[], fresh: number, at: number, end: number) => {
    if (taken.length + fresh === 0) return;
    const outcome = studyAhead(
      {
        cards: [...taken.map(({ memory }) => memory), ...Array.from({ length: fresh }, () => null)],
        at: toSeconds(at),
        until: toSeconds(at + taken.length * reviewMs + fresh * firstMs),
        end: toSeconds(end),
        misses,
        before: studied,
      },
      model,
    );
    if ("error" in outcome)
      throw new Error(`the engine refused a day ahead: ${outcome.error.kind}`);
    studied += taken.length + fresh;
    const after = new Map(taken.map(({ id }, index) => [id, outcome.ok[index]]));
    current = current.map((card) => {
      const next = after.get(card.id);
      return next ? { ...card, memory: next.memory, due: Number(next.due) * 1000 } : card;
    });
    for (const { memory, due } of outcome.ok.slice(taken.length)) {
      begun += 1;
      const id = newId(begun);
      current.push({ id, memory, due: Number(due) * 1000 });
    }
  };

  let start = studyDayStart(now, timeZone);
  let end = studyDayEnd(start, timeZone);
  const answered = new Set(
    cards.flatMap(({ id, memory }) => (memory.lastReview >= toSeconds(start) ? [id] : [])),
  );
  const missed = cards.filter(({ id }) => left.has(id) && answered.has(id));
  const reviewed = Object.keys(before).length;
  let news = unstarted;
  const today = goalOf(start, answered, before, unstarted + startedToday);
  const theirs = new Set(exam?.cards);
  let theirNews = exam?.unstarted ?? 0;

  /** Studies as `study` does, the new cards started being of the exam's notes. */
  const studyExam = (taken: AheadCard[], fresh: number, at: number, end: number) => {
    const first = begun;
    study(taken, fresh, at, end);
    for (let index = first; index < begun; index += 1) theirs.add(newId(index + 1));
    theirNews -= fresh;
  };

  /** The cards of the exam's notes due before the exam [daysLeft] study days before it. */
  const dueOfExam = (daysLeft: number) =>
    dueBy(daysLeft === 1 ? studyDayEnd(end, timeZone) : end).filter(({ id }) => theirs.has(id));

  if (exam) {
    const due = dueOfExam(exam.on.daysLeft)
      .filter(({ id }) => !answered.has(id))
      .slice(0, exam.head.reviews);
    news -= exam.head.fresh;
    studyExam([...missed, ...due], exam.head.fresh, now, end);
  } else {
    const freshToday = Math.max(0, today.fresh - startedToday);
    news -= freshToday;
    study(
      [
        ...missed,
        ...dueBy(end)
          .filter(({ id }) => !answered.has(id))
          .slice(0, Math.max(0, today.reviews - reviewed)),
      ],
      freshToday,
      now,
      end,
    );
  }
  const counts: number[] = [];
  while (counts.length < upcomingDays) {
    start = end;
    end = studyDayEnd(start, timeZone);
    const daysLeft = exam ? exam.on.daysLeft - counts.length - 1 : -1;
    if (exam && daysLeft >= 0) {
      const states = Object.fromEntries(
        current.map(({ id, memory, due }) => [
          id,
          { due, lastReview: Number(memory.lastReview) * 1000 },
        ]),
      );
      const cards = examCardsOf(
        current.flatMap(({ id }) => (theirs.has(id) ? [id] : [])),
        { states, history: {}, start, timeZone },
      );
      const goal = examGoalOf(days, {
        daysLeft,
        savedDaysLeft: exam.on.savedDaysLeft,
        savedDays: exam.on.savedDays,
        cards: { ...cards, unstarted: theirNews },
        model,
      });
      const taken = dueOfExam(daysLeft).slice(0, goal.reviews);
      news -= goal.fresh;
      counts.push(taken.length + goal.fresh);
      studyExam(taken, goal.fresh, start + studiedAfterMs, end);
      continue;
    }
    const goal = goalOf(start, new Set(), {}, news);
    const taken = dueBy(end).slice(0, goal.reviews);
    news -= goal.fresh;
    counts.push(taken.length + goal.fresh);
    study(taken, goal.fresh, start + studiedAfterMs, end);
  }
  return counts;
}

/** [milliseconds] in the engine's whole seconds, truncated as the phone truncates them. */
function toSeconds(milliseconds: number): bigint {
  return BigInt(Math.trunc(milliseconds / 1000));
}
