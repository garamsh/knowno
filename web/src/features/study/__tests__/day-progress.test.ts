import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { readDayProgress } from "../day-progress";
import type { Today } from "../read-today";

const start = Date.parse("2027-01-10T04:00:00Z");

/** A day with [answers], its cards new, as the days [before] left goals. */
const today = (
  answers: [string, "know" | "dontKnow"][],
  {
    goals = [],
    drawnOnShort = new Map(),
    daysBefore = [],
    states = {},
    startedToday = answers.length,
  }: Partial<Pick<Today, "goals" | "drawnOnShort" | "daysBefore" | "states" | "startedToday">> = {},
) =>
  ({
    answers: answers.map(([cardId, answer]) => ({
      cardId: cardId as CardId,
      answer,
      reviewedAt: start + 1000,
      durationMs: 1000,
    })),
    daysBefore,
    before: {},
    goals,
    day: { start, end: start + 86_400_000 },
    model: "fsrs7",
    startedToday,
    states,
    history: {},
    studyTime: null,
    timeZone: "UTC",
    drawnOnShort,
  }) as unknown as Today;

const cards = (...ids: string[]) => ids.map((id) => ({ id: id as CardId, createdAt: 0 }));

describe("today's goal", () => {
  it("counts the known as finished and drops a missed card since deleted from the goal", () => {
    const progress = readDayProgress(
      today(
        [
          ["a", "know"],
          ["gone", "dontKnow"],
        ],
        { states: { ["a" as CardId]: { lastReview: start, due: start + 2 * 86_400_000 } } },
      ),
      cards("a", "b"),
    );
    expect(progress).toMatchObject({ goal: 2, finished: 1, drawn: 2, cards: 2, met: true });
  });

  it("takes a day stored short as reached by the cards it drew", () => {
    const every = cards(...Array.from({ length: 100 }, (_, index) => `n${String(index)}`));
    const goals = [{ day: "2027-01-09", goal: 25, finished: 20, met: false }];
    const daysBefore = Array.from({ length: 14 }, () => ({
      reviewMs: 24_000,
      reviews: 3,
      firstMs: 128_000,
      firstAnswers: 8,
      reviewCards: 2,
      firstMisses: 2,
      reviewMisses: 0,
    }));
    const short = readDayProgress(today([], { goals, daysBefore }), every).goal;
    const drawn = readDayProgress(
      today([], { goals, daysBefore, drawnOnShort: new Map([["2027-01-09", 25]]) }),
      every,
    ).goal;
    expect(drawn).toBeGreaterThan(short);
  });
});
