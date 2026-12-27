import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import type { CardId, DeckId } from "@/features/decks";
import { textContent } from "@/testing/content";

import { loadEngine } from "../engine";
import { reshowAt } from "../missed-cards";
import type { CardStates } from "../queue";
import { type StudyCard, StudySession } from "../session";
import { unknownPace } from "../study-time";

// When a missed card is shown again, on the shared fixture supabase/fixtures/study-day/reshow.json,
// which app/test/study/reshow_fixture_test.dart reads too, so the phone and the web show the same
// cards in the same order.

type Case = {
  name: string;
  now: string;
  /** The new cards left today, in order. */
  new: string[];
  /** The cards missed before the session opened, with the FSRS-7 memory the miss left. */
  missed: {
    card: string;
    stability: number;
    stabilityFast: number;
    difficulty: number;
    lastReview: string;
  }[];
  /**
   * Each step: the seconds the clock moved before it, and whether the answer was "안다", or the
   * position of an answer changed.
   */
  steps: [number, boolean | number][];
  /** The card on screen as the session opens and after each step; null once none is left. */
  shows: (string | null)[];
};

const root = path.join(import.meta.dirname, "../../../../..");
const cases = JSON.parse(
  readFileSync(path.join(root, "supabase/fixtures/study-day/reshow.json"), "utf8"),
) as Case[];

const card = (name: string): StudyCard => ({
  id: name as CardId,
  deckId: "d1" as DeckId,
  front: [textContent(name)],
  back: [textContent(name)],
  createdAt: 0,
  text: { front: name, back: name },
  frontLength: name.length,
});

beforeAll(loadEngine);

describe("a missed card shown again", () => {
  it.each(cases)("$name", ({ now: opened, new: fresh, missed, steps, shows }) => {
    let now = Date.parse(opened);
    let id = 0;
    const before: CardStates = {};
    for (const { card: name, lastReview, ...fsrs7 } of missed) {
      const at = Date.parse(lastReview);
      before[name as CardId] = { lastReview: at, due: at + 86_400_000, fsrs7 };
    }
    const study = new StudySession(
      {
        startedAt: now,
        version: "v1",
        day: { start: now - 5 * 3_600_000, end: now + 19 * 3_600_000 },
        queue: { cards: fresh.map(card), fresh: fresh.length, backlog: false },
        relearn: missed.map(({ card: name }) => card(name)),
        resumed: false,
        earlier: null,
        more: [],
        extra: [],
        before,
        model: "fsrs7",
        pace: unknownPace,
        goal: null,
        today: {
          answers: missed.map(({ card: name, lastReview }) => ({
            cardId: name as CardId,
            answer: "dontKnow",
            reviewedAt: Date.parse(lastReview),
            durationMs: 0,
          })),
          answeredAnyDeck: missed.length > 0,
          streakBefore: 0,
        },
      },
      () => now,
      () => `review${String((id += 1))}`,
    );
    const current = () => {
      const view = study.view();
      return view.kind === "studying" ? view.current.id : null;
    };
    const shown = [current()];
    for (const [seconds, done] of steps) {
      now += seconds * 1000;
      if (typeof done === "number") study.toggle(done);
      else study.answer(done ? "know" : "dontKnow");
      shown.push(current());
    }
    expect(shown).toEqual(shows);
  });
});

describe("reshowAt", () => {
  it("is null for a card whose stored state FSRS-7 has not computed", () => {
    const stored = { lastReview: 0, due: 86_400_000 };
    const missed = [{ answer: "dontKnow", at: 86_400_000 }] as const;
    expect(reshowAt(undefined, missed, "fsrs7")).not.toBeNull();
    expect(reshowAt(stored, missed, "fsrs7")).toBeNull();
  });
});
