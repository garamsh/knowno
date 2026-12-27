import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import type { CardId, DeckId } from "@/features/decks";
import { textContent } from "@/testing/content";

import { loadEngine } from "../engine";
import { type CardStates, defaultDailyMinutes } from "../queue";
import { type StudyCard, StudySession } from "../session";
import { cappedMs, paceOf } from "../study-time";
import { type GivenAnswer, type Model, repeatAt } from "../waiting-cards";

// When a card answered today is shown again, on the shared fixture
// supabase/fixtures/study-day/reshow.json,
// which app/test/study/reshow_fixture_test.dart reads too, so the phone and the web show the same
// cards in the same order.

type Case = {
  name: string;
  now: string;
  /** The new cards left today, in order. */
  new: string[];
  /** The daily minutes, or the default. */
  minutes?: number;
  /** The model the account runs, FSRS-7 without one. */
  model?: Model;
  /**
   * The cards answered before the session opened, last in its day: every answer, whether "안다", and
   * the seconds it took, 0 without them.
   */
  answered: { card: string; answers: [string, boolean, number?][] }[];
  /**
   * Each step: the seconds the clock moved before it, and whether the answer was "안다", or the
   * position of an answer changed.
   */
  steps: [number, boolean | number][];
  /** The card on screen as the session opens and after each step; null once none is left. */
  shows: (string | null)[];
  /** How many cards are done after the last step. */
  done: number;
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

describe("a card shown again in its day", () => {
  it.each(cases)("$name", ({ now: opened, new: fresh, answered, steps, shows, ...rest }) => {
    let now = Date.parse(opened);
    let id = 0;
    const model = rest.model ?? "fsrs7";
    const day = { start: now - 5 * 3_600_000, end: now + 19 * 3_600_000 };
    const history: Partial<Record<CardId, GivenAnswer[]>> = {};
    for (const { card: name, answers } of answered) {
      history[name as CardId] = answers.map(([at, known]) => ({
        answer: known ? "know" : "dontKnow",
        at: Date.parse(at),
      }));
    }
    const today = answered.flatMap(({ card: name, answers }) =>
      answers
        .map(([at, known, seconds = 0]) => ({
          cardId: name as CardId,
          answer: known ? ("know" as const) : ("dontKnow" as const),
          reviewedAt: Date.parse(at),
          durationMs: seconds * 1000,
        }))
        .filter(({ reviewedAt }) => reviewedAt >= day.start),
    );
    const knownToday = ({ card: name }: { card: string }) =>
      today.some(({ cardId, answer }) => cardId === name && answer === "know");
    // What the last answer leaves: due on a later day, so today's list places each by its answers.
    const before: CardStates = {};
    for (const { cardId, reviewedAt } of today) {
      before[cardId] = { lastReview: reviewedAt, due: reviewedAt + 86_400_000 };
    }
    const study = new StudySession(
      {
        startedAt: now,
        version: "v1",
        day,
        queue: { cards: fresh.map(card), fresh: fresh.length, backlog: false },
        relearn: answered
          .filter((stored) => !knownToday(stored))
          .map(({ card: name }) => card(name)),
        known: answered.filter(knownToday).map(({ card: name }) => card(name)),
        history,
        resumed: false,
        earlier: null,
        more: [],
        extra: [],
        before,
        model,
        pace: paceOf([], "fsrs7"),
        dailyMinutes: rest.minutes ?? defaultDailyMinutes,
        goal: null,
        today: {
          answers: today,
<<<<<<< HEAD
          studiedMs: 0,
          met: false,
=======
          studiedMs: today.reduce((sum, { durationMs }) => sum + cappedMs(durationMs), 0),
          answeredAnyDeck: today.length > 0,
>>>>>>> origin/feat/expected-study-time
          streakBefore: 0,
          weekBefore: [],
          date: 0,
        },
        elsewhere: { cards: 0, timeSpentMs: 0, left: { cards: 0, minutes: 0 } },
        unfinished: true,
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
    expect(study.view().done).toBe(rest.done);
  });
});

describe("repeatAt", () => {
  it("is null for a card whose stored state FSRS-7 has not computed", () => {
    const stored = { lastReview: 0, due: 86_400_000 };
    const missed = [{ answer: "dontKnow", at: 86_400_000 }] as const;
    const day = { start: 86_400_000, end: 2 * 86_400_000 };
    expect(repeatAt(undefined, missed, day, "fsrs7")).not.toBeNull();
    expect(repeatAt(stored, missed, day, "fsrs7")).toBeNull();
  });
});
