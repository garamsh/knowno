import type { CardId } from "@/features/decks";
import {
  type Model,
  repeatAt as engineRepeatAt,
  type ReviewRecord,
} from "@/design/engine-wasm/knowno_engine_wasm.js";

import type { Answer } from "./answer-write";
import type { CardState } from "./queue";

export type { Model };

/** The fewest other cards answered before a card is shown again at its time (ADR 0292). */
export const reshowOthersMin = 3;

/**
 * How long before its time a known card is shown when no other is left, once a study day, in
 * milliseconds (ADR 0329).
 */
export const earlyRepeatMaxMs = 30 * 60_000;

/** An answer as the engine reads it, its time in milliseconds since the epoch. */
export type GivenAnswer = { answer: Answer; at: number };

/**
 * When a card answered in a study day is shown again in it, in milliseconds since the epoch;
 * whether it was known in the day; and whether it was shown early in it, before the time an earlier
 * "안다" of the day set.
 */
export type DayRepeat = { at: number; known: boolean; early: boolean };

/**
 * When a card is shown again in the study day [day], after [answers], those given since [before],
 * its state before them, in the order given. [before] is none for a new card, and when [answers]
 * are every answer to the card. Null when it is not shown again in the day, when [model], the
 * account's latest, is FSRS-6, which counts whole days, and for answers the engine refuses. The
 * engine must be loaded; it counts whole seconds, so times are truncated. An answer dated before the
 * one ahead of it, the clock set back, is taken at once after that one, and the wait still counts
 * from its own time.
 */
export function repeatAt(
  before: CardState | undefined,
  answers: readonly GivenAnswer[],
  day: { start: number; end: number },
  model: Model,
): DayRepeat | null {
  const answered = answers.at(-1);
  if (!answered || (before && !before.fsrs7)) return null;
  let last = before ? toSeconds(before.lastReview) : null;
  const reviews: ReviewRecord[] = [];
  for (const { answer, at } of answers) {
    last = Math.max(last ?? toSeconds(at), toSeconds(at));
    reviews.push({ answer, at: BigInt(last) });
  }
  if (last === null) return null;
  const outcome = engineRepeatAt(
    before?.fsrs7
      ? { model: "fsrs7", ...before.fsrs7, lastReview: BigInt(toSeconds(before.lastReview)) }
      : null,
    reviews,
    // The last answer counts in the day whatever its time: a session goes on in the day it opened
    // in, and its clock may be set back.
    BigInt(Math.min(toSeconds(day.start), last)),
    BigInt(Math.max(toSeconds(day.end), last + 1)),
    model,
  );
  if ("error" in outcome || outcome.ok === null) return null;
  const { at, known, early } = outcome.ok;
  return { at: (toSeconds(answered.at) + Number(at) - last) * 1000, known, early };
}

function toSeconds(milliseconds: number): number {
  return Math.trunc(milliseconds / 1000);
}

type Waiting<C> = {
  card: C;
  /** Whether its last answer is "모른다". */
  missed: boolean;
  answeredAt: number;
  repeat: DayRepeat;
  /** The answers the session had taken with its last one; 0 for one given before it. */
  answered: number;
};

/**
 * The cards answered in a study day that wait to be shown again in it, each at the time the engine
 * sets (ADR 0292, ADR 0329). It reads no clock: the session passes the time and how many answers it
 * has taken.
 */
export class WaitingCards<C extends { id: CardId }> {
  private readonly waiting: Waiting<C>[] = [];

  /** Puts a card to wait, counting other cards from the session's first `answered` answers on. */
  add(waiting: Waiting<C>): void {
    this.remove(waiting.card.id);
    // The earliest answer first; of two at one time, the first put here.
    const later = this.waiting.findIndex(({ answeredAt }) => answeredAt > waiting.answeredAt);
    this.waiting.splice(later === -1 ? this.waiting.length : later, 0, waiting);
  }

  /** Takes [cardId] out, and returns whether it was waiting. */
  remove(cardId: CardId): boolean {
    const at = this.waiting.findIndex(({ card }) => card.id === cardId);
    if (at === -1) return false;
    this.waiting.splice(at, 1);
    return true;
  }

  /** The cards whose last answer is "모른다". */
  get missed(): C[] {
    return this.waiting.filter((waiting) => waiting.missed).map(({ card }) => card);
  }

  /**
   * Takes out the card to show at [now], or none for the session's queue to go on. In this order:
   *
   * - of the cards whose time has come and that `reshowOthersMin` others were answered after, the
   *   earliest missed, then the known one due first;
   * - with `nothingElse` to show, the earliest missed, whatever its time;
   * - with `nothingElse` still, the known card due first, when its time has come, or comes within
   *   `earlyRepeatMaxMs` and it was not shown early today.
   *
   * A clock set back before a card's answer would hold it for as long as the clock moved, so
   * its time counts as come. With `missedOnly`, no known card is taken.
   */
  next(
    now: number,
    {
      answered,
      nothingElse,
      missedOnly = false,
    }: { answered: number; nothingElse: boolean; missedOnly?: boolean },
  ): C | undefined {
    const isDue = ({ repeat, answeredAt }: Waiting<C>) => now >= repeat.at || now < answeredAt;
    const missed = this.waiting.filter((waiting) => waiting.missed);
    const known = this.waiting
      .filter((waiting) => !missedOnly && !waiting.missed)
      .sort((a, b) => a.repeat.at - b.repeat.at);
    const ready = [...missed, ...known].find(
      (waiting) => answered - waiting.answered >= reshowOthersMin && isDue(waiting),
    );
    const next =
      ready ??
      (nothingElse
        ? (missed[0] ??
          known.find(
            (waiting) =>
              isDue(waiting) ||
              (!waiting.repeat.early && waiting.repeat.at <= now + earlyRepeatMaxMs),
          ))
        : undefined);
    if (next) this.remove(next.card.id);
    return next?.card;
  }
}
