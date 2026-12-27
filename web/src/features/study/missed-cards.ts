import type { CardId } from "@/features/decks";
import {
  type Model,
  reshowAt as engineReshowAt,
  type ReviewRecord,
} from "@/design/engine-wasm/knowno_engine_wasm.js";

import type { Answer } from "./answer-write";
import type { CardState } from "./queue";

export type { Model };

/** The fewest other cards answered before a missed card is shown again at its time (ADR 0292). */
export const reshowOthersMin = 3;

/** An answer as the engine reads it, its time in milliseconds since the epoch. */
export type GivenAnswer = { answer: Answer; at: number };

/**
 * When a card missed at the last of [answers] is shown again the same day: once its recall falls to
 * the level the engine sets, in milliseconds since the epoch. [before] is its stored state before
 * them, none for a new card, and [answers] those given since, in the order given; with none,
 * [before] holds the miss. Null when [model], the account's latest, is FSRS-6, which counts whole
 * days, and for answers the engine refuses. The engine must be loaded; it counts whole seconds, so
 * times are truncated. An answer dated before the one ahead of it, the clock set back, is taken at
 * once after that one, and the wait still counts from its own time.
 */
export function reshowAt(
  before: CardState | undefined,
  answers: readonly GivenAnswer[],
  model: Model,
): number | null {
  if (before && !before.fsrs7) return null;
  let last = before ? toSeconds(before.lastReview) : null;
  const reviews: ReviewRecord[] = [];
  for (const { answer, at } of answers) {
    last = Math.max(last ?? 0, toSeconds(at));
    reviews.push({ answer, at: BigInt(last) });
  }
  const outcome = engineReshowAt(
    before?.fsrs7
      ? { model: "fsrs7", ...before.fsrs7, lastReview: BigInt(toSeconds(before.lastReview)) }
      : null,
    reviews,
    model,
  );
  if ("error" in outcome || outcome.ok === null || last === null) return null;
  const missed = answers.at(-1);
  return ((missed ? toSeconds(missed.at) : last) + Number(outcome.ok) - last) * 1000;
}

function toSeconds(milliseconds: number): number {
  return Math.trunc(milliseconds / 1000);
}

/** A card waiting to be shown again: when it was missed, and the session's answers by then. */
type Missed<C> = { card: C; missedAt: number; showAt: number; answered: number };

/**
 * The cards missed in a session and not yet shown again, each with when its recall falls to the
 * level it is shown again at (ADR 0292). It reads no clock: the session passes the time, and how
 * many answers it has taken.
 */
export class MissedCards<C extends { id: CardId }> {
  private readonly waiting: Missed<C>[] = [];

  /** Puts a card to wait, counting other cards from the session's first `answered` answers on. */
  add(missed: Missed<C>): void {
    this.remove(missed.card.id);
    // The earliest miss first; of two at one time, the first put here.
    const later = this.waiting.findIndex(({ missedAt }) => missedAt > missed.missedAt);
    this.waiting.splice(later === -1 ? this.waiting.length : later, 0, missed);
  }

  /** Whether [cardId] waits. */
  has(cardId: CardId): boolean {
    return this.waiting.some(({ card }) => card.id === cardId);
  }

  /** Takes [cardId] out, and returns whether it was waiting. */
  remove(cardId: CardId): boolean {
    const at = this.waiting.findIndex(({ card }) => card.id === cardId);
    if (at === -1) return false;
    this.waiting.splice(at, 1);
    return true;
  }

  /**
   * Takes out the card to show at [now], after [answered] answers of the session: the earliest
   * missed of those whose time has come and that [reshowOthersMin] others were answered after; with
   * [nothingElse] to show, the earliest missed of all; otherwise none. A clock set back before a
   * card's miss would hold it for as long as the clock moved, so its time counts as come.
   */
  next(now: number, answered: number, nothingElse: boolean): C | undefined {
    const ready = this.waiting.findIndex(
      (missed) =>
        answered - missed.answered >= reshowOthersMin &&
        (now >= missed.showAt || now < missed.missedAt),
    );
    if (ready === -1 && !nothingElse) return undefined;
    return this.waiting.splice(Math.max(ready, 0), 1)[0]?.card;
  }
}
