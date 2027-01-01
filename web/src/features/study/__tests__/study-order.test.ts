import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { loadEngine } from "../engine";
import type { CardStates } from "../queue";
import { dueCount, earlyOrder, goalOrder, studyOrder } from "../study-order";

// The order a session takes its cards in, on the shared fixture
// supabase/fixtures/study-day/order.json, which app/test/study/study_order_test.dart reads too, so
// the phone and the web take the same cards. `early` is over all of a case's cards.

type Fixture = {
  start: string;
  end: string;
  cases: {
    name: string;
    cards: {
      id: CardId;
      createdAt: string;
      lastReview?: string;
      due?: string;
      recall?: number;
      answers?: [string, boolean][];
    }[];
    first: string[];
    fresh: number;
    backlog: boolean;
    early: string[];
    due: number;
  }[];
  goalOrders: {
    name: string;
    ordered: string[];
    fresh: number;
    head: { reviews: number; fresh: number };
    expect: string[];
  }[];
};

const fixture = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../../supabase/fixtures/study-day/order.json"),
    "utf8",
  ),
) as Fixture;
const day = { start: Date.parse(fixture.start), end: Date.parse(fixture.end) };

beforeAll(loadEngine);

describe("the order of a session's cards", () => {
  it.each(fixture.cases)("$name", ({ cards: given, first, fresh, backlog, early, due }) => {
    const cards = given.map(({ id, createdAt }) => ({ id, createdAt: Date.parse(createdAt) }));
    const states: CardStates = {};
    const recalls = new Map<CardId, number>();
    for (const { id, lastReview, due: at, recall } of given) {
      if (lastReview && at)
        states[id] = { lastReview: Date.parse(lastReview), due: Date.parse(at) };
      if (recall !== undefined) recalls.set(id, recall);
    }
    const answers = given.flatMap(({ id, answers: own = [] }) =>
      own.map(([at, known]) => ({
        cardId: id,
        answer: known ? ("know" as const) : ("dontKnow" as const),
        reviewedAt: Date.parse(at),
      })),
    );
    const answered = new Set(
      answers.filter(({ reviewedAt }) => reviewedAt >= day.start).map(({ cardId }) => cardId),
    );

    const order = studyOrder(cards, states, { answered, end: day.end });
    expect(order.cards.map(({ id }) => id)).toEqual(first);
    expect({ fresh: order.fresh, backlog: order.backlog }).toEqual({ fresh, backlog });
    expect(earlyOrder(cards, recalls, answered).map(({ id }) => id)).toEqual(early);
    expect(
      dueCount(
        cards.map(({ id }) => id),
        states,
        answers,
        day,
      ),
    ).toBe(due);
  });
});

describe("the order the day's goal takes them in", () => {
  it.each(fixture.goalOrders)("$name", ({ ordered, fresh, head, expect: taken }) => {
    expect(goalOrder(ordered, fresh, head)).toEqual(taken);
  });
});
