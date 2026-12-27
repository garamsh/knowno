import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { dailyMinuteStep, defaultDailyMinutes, maxDailyMinutes, minDailyMinutes } from "../queue";
import {
  dailyNewCards,
  dailyReviews,
  dayLoad,
  daysToStartAll,
  type MinutesPlan,
  minutesPreview,
  paceOf,
  sessionMinutes,
  type StudyDayTotal,
  totalOf,
} from "../study-time";

// The figures themselves are held to the shared fixture, in study-plan-fixture.test.ts.

/**
 * A study day of [reviews] review cards at [reviewMs] each and [firsts] new cards at [firstMs]
 * each, every card answered once, with [firstMisses] and [reviewMisses] of them missed.
 */
function studyDay({
  reviews = 20,
  reviewMs = 4000,
  firsts = 20,
  firstMs = 8000,
  firstMisses = 0,
  reviewMisses = 0,
}: Partial<StudyDayTotal> & { firsts?: number } = {}): StudyDayTotal {
  return {
    reviewMs: reviews * reviewMs,
    reviews,
    firstMs: firsts * firstMs,
    firstAnswers: firsts,
    reviewCards: reviews,
    firstMisses,
    reviewMisses,
  };
}

describe("the figure", () => {
  it("expects a card to take the answers the user's misses bring, at the user's own times, a new card and a review apart", () => {
    // 980 of each kind with the 20 the defaults count as: a first answer takes 8.04 s and a later
    // one 4.12 s; 49.2% of the review cards are missed, and 10.28% of the new.
    const days = [studyDay({ reviews: 980, firsts: 980, reviewMisses: 490, firstMisses: 98 })];

    // 4.12 s x (1 + 0.492 / 0.85), and 8.04 s + 4.12 s x 0.1028 x (1 / 0.85 + 1 + 0.1 / 0.85).
    expect(paceOf(days, "fsrs7")).toEqual({ reviewMs: 6505, firstMs: 9012 });
    // Under FSRS-6 a new card known after a miss does not come once more.
    expect(paceOf(days, "fsrs6")).toEqual({ reviewMs: 6505, firstMs: 8538 });
    // Control: with none missed each takes little more than its one answer.
    const known = [studyDay({ reviews: 980, firsts: 980 })];
    expect(paceOf(known, "fsrs7")).toEqual({ reviewMs: 4130, firstMs: 8085 });
  });

  it("takes the default misses from a server that does not count them, and the user's own times", () => {
    const uncounted = [studyDay({ firstMisses: null, reviewMisses: null })];

    expect(paceOf(uncounted, "fsrs7")).toEqual({ reviewMs: 7824, firstMs: 12854 });
    // Control: the same day with its misses counted.
    expect(paceOf([studyDay()], "fsrs7")).toEqual({ reviewMs: 7412, firstMs: 10927 });
  });

  it("defaults to 20 minutes, offers 5 to 180 in steps of 5, and takes 19 new cards on the first day", () => {
    expect(defaultDailyMinutes).toBe(20);
    expect(dailyMinuteStep).toBe(5);
    expect([minDailyMinutes, maxDailyMinutes]).toEqual([5, 180]);
    expect(paceOf([], "fsrs7")).toEqual({ reviewMs: 11176, firstMs: 15506 });
    expect(dailyNewCards(dayLoad([], 0, "fsrs7"), defaultDailyMinutes)).toBe(19);
  });

  it("counts the days after today until the new cards are all started: none when today takes them all, by the daily figure after, and never with none a day", () => {
    const days = (remaining: number, today: number, perDay: number) =>
      daysToStartAll({ remaining, today, perDay });

    expect(days(10, 15, 15)).toBe(0);
    expect(days(15, 15, 15)).toBe(0);
    // 85 left after today, 15 a day: six more days.
    expect(days(100, 15, 15)).toBe(6);
    expect(days(16, 15, 15)).toBe(1);
    // 30 left after today, 15 a day: exactly two more days.
    expect(days(45, 15, 15)).toBe(2);
    // Control: none a day after today never takes them all.
    expect(days(16, 15, 0)).toBeNull();
    expect(days(15, 15, 0)).toBe(0);
  });

  it("lets a recent fast week outweigh an older slow month in the review pace", () => {
    // 23 study days of reviews at 8 s, then 7 at 4 s, ten reviews each.
    const days = [
      ...Array.from({ length: 23 }, () => studyDay({ reviews: 10, reviewMs: 8000 })),
      ...Array.from({ length: 7 }, () => studyDay({ reviews: 10 })),
    ];

    // Nearer the 4.4 s of a month like the week than the 8.2 s of one like the month.
    expect(paceOf(days, "fsrs7").reviewMs).toBe(6194);
  });

  it("moves from the defaults to the user's own as the answers come", () => {
    const after = (count: number) =>
      paceOf([studyDay({ reviews: count, firsts: count })], "fsrs7").reviewMs;

    // 11.2 s with no answer, half way at as many as the defaults count as, then the user's 4 s.
    expect([0, 20, 980, 100_000].map(after)).toEqual([11176, 7412, 4130, 4001]);
  });

  it("takes one review a day at least, however long a card takes", () => {
    const reviews = (reviewMs: number) =>
      dailyReviews(dayLoad([studyDay({ reviewMs })], 9, "fsrs7"), 5);
    expect(reviews(100_000)).toBe(5);
    expect(reviews(800_000)).toBe(1);
  });

  it("gives a day its cards after answers of no time", () => {
    const load = dayLoad([studyDay({ reviewMs: 0, firstMs: 0 })], 0, "fsrs7");
    expect(dailyNewCards(load, 5)).toBe(10);
  });

  it("counts a session's minutes from its reviews and its new cards at their paces, rounded up", () => {
    // 30 reviews at 4 s and 15 new cards at 8 s: 4 minutes.
    expect(sessionMinutes(30, 15, { reviewMs: 4000, firstMs: 8000 })).toBe(4);
    expect(sessionMinutes(30, 16, { reviewMs: 4000, firstMs: 8000 })).toBe(5);
  });
});

// The same plans as app/test/study/daily_minutes_test.dart, with the same figures.
describe("what a choice of minutes means", () => {
  const plan = ({
    due = 0,
    ...fields
  }: Partial<MinutesPlan> & { due?: number; unstarted: number }): MinutesPlan => ({
    today: Date.UTC(2026, 0, 15),
    load: dayLoad([], due, "fsrs7"),
    started: 0,
    ...fields,
  });

  it("takes today the new cards the minutes leave room for, less those started today", () => {
    // 20 min take 19 a day, of which 8 were started today; 69 left after today: four more days.
    expect(minutesPreview(plan({ started: 8, unstarted: 80 }), 20)).toEqual({
      fresh: 11,
      after: 4,
    });
  });

  it("puts due reviews first, so a backlog of them leaves no new card", () => {
    // 60 due reviews at 11.2 s take over 11 minutes.
    expect(minutesPreview(plan({ due: 60, unstarted: 50 }), 10)).toEqual({
      fresh: 0,
      after: null,
    });
    // Control: five more minutes leave room for more.
    expect(minutesPreview(plan({ due: 60, unstarted: 50 }), 15).fresh).toBe(14);
  });

  it("takes no more than the cards left, and with none left counts no day", () => {
    expect(minutesPreview(plan({ unstarted: 7 }), 20)).toEqual({ fresh: 7, after: 0 });
    expect(minutesPreview(plan({ unstarted: 0 }), 20)).toEqual({ fresh: 0, after: null });
  });
});

describe("totalOf", () => {
  it("counts a card missed by its first answer of the day alone, a new card's and a review card's apart", () => {
    const answer = (cardId: string, known: boolean, seconds: number) => ({
      cardId: cardId as CardId,
      answer: known ? ("know" as const) : ("dontKnow" as const),
      durationMs: seconds * 1000,
    });
    expect(
      totalOf(
        [
          answer("new", false, 40),
          answer("review", true, 5),
          answer("new", false, 4),
          answer("review", false, 3),
          answer("missed", false, 2),
          answer("missed", false, 1),
        ],
        new Set(["review", "missed"] as CardId[]),
      ),
    ).toEqual({
      firstMs: 30_000,
      firstAnswers: 1,
      firstMisses: 1,
      reviewMs: 15_000,
      reviews: 5,
      reviewCards: 2,
      reviewMisses: 1,
    });
  });
});
