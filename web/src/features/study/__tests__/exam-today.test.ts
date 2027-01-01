import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import type { CardId, DeckId } from "@/features/decks";

import { loadEngine } from "../engine";
import { examDayOf } from "../exam-today";
import type { CardStates } from "../queue";
import { examOrder } from "../study-order";
import type { GivenAnswer } from "../waiting-cards";

// A study day while an exam is on, on the shared fixture
// supabase/fixtures/study-day/exam-today.json, which app/test/study/exam_today_test.dart reads too.

type Fixture = {
  timeZone: string;
  start: string;
  cases: {
    name: string;
    daysLeft: number;
    cards: { id: CardId; lastReview?: string; due?: string; answers?: string[] }[];
    kept?: number;
    most: number;
    expect: {
      cards: number;
      reviews: number;
      due: number;
      head: { reviews: number; fresh: number };
    };
  }[];
  orders: {
    name: string;
    ordered: string[];
    fresh: number;
    chosen: string[];
    head: { reviews: number; fresh: number };
    expect: string[];
  }[];
};

const fixture = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../../supabase/fixtures/study-day/exam-today.json"),
    "utf8",
  ),
) as Fixture;

beforeAll(loadEngine);

describe("a study day while an exam is on", () => {
  it.each(fixture.cases)("$name", ({ daysLeft, cards, kept, most, expect: want }) => {
    const states: Record<string, unknown> = {};
    const history: Record<string, GivenAnswer[]> = {};
    for (const { id, lastReview, due, answers } of cards) {
      if (lastReview && due)
        states[id] = {
          stability: 5,
          difficulty: 5,
          lastReview: Date.parse(lastReview),
          due: Date.parse(due),
        };
      if (answers)
        history[id] = answers.map(
          (at) => ({ rating: "good", at: Date.parse(at) }) as unknown as GivenAnswer,
        );
    }

    const day = examDayOf(
      { deckIds: ["d" as DeckId], daysLeft, savedDaysLeft: daysLeft, savedDays: [] },
      {
        chosen: cards.map(({ id }) => id),
        states: states as CardStates,
        history,
        start: Date.parse(fixture.start),
        timeZone: fixture.timeZone,
        days: [],
        model: "fsrs7",
        kept,
        most,
      },
    );

    expect({ cards: day.cards, reviews: day.reviews, due: day.due, head: day.head }).toEqual(want);
  });

  it.each(fixture.orders)("$name", ({ ordered, fresh, chosen, head, expect: want }) => {
    expect(examOrder(ordered, fresh, head, (card) => chosen.includes(card))).toEqual(want);
  });
});
