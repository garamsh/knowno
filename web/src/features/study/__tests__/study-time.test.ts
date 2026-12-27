import { describe, expect, it } from "vitest";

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
  unknownPace,
} from "../study-time";

// The figures themselves are held to the shared fixture, in study-plan-fixture.test.ts.

/**
 * A study day of [reviews] review cards at [reviewMs] each and [firsts] new cards at [firstMs]
 * each, every card answered once.
 */
function studyDay({
  reviews = 20,
  reviewMs = 4000,
  firsts = 20,
  firstMs = 8000,
}: { reviews?: number; reviewMs?: number; firsts?: number; firstMs?: number } = {}): StudyDayTotal {
  return {
    reviewMs: reviews * reviewMs,
    reviews,
    firstMs: firsts * firstMs,
    firstAnswers: firsts,
    reviewCardMs: reviews * reviewMs,
    reviewCards: reviews,
  };
}

describe("the figure", () => {
  it("counts a card with every answer to it: a new card with its re-shows of the day, a review card with its own", () => {
    // 20 new cards and 20 review cards, each answered at 6 s then at 3 s.
    const both: StudyDayTotal = {
      reviewMs: 20 * 3000 + 20 * 9000,
      reviews: 60,
      firstMs: 20 * 6000,
      firstAnswers: 20,
      reviewCardMs: 20 * 9000,
      reviewCards: 20,
    };

    expect(paceOf([both])).toEqual({ reviewMs: 9000, firstMs: 9000 });
  });

  it("defaults to 20 minutes, offers 5 to 180 in steps of 5, and takes 18 new cards on the first day", () => {
    expect(defaultDailyMinutes).toBe(20);
    expect(dailyMinuteStep).toBe(5);
    expect([minDailyMinutes, maxDailyMinutes]).toEqual([5, 180]);
    expect(paceOf([])).toEqual(unknownPace);
    expect(dailyNewCards(dayLoad([], 0), defaultDailyMinutes)).toBe(18);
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

    // Nearer the week's 4 s than the month's 8.
    expect(paceOf(days).reviewMs).toBeLessThan(6000);
  });

  it("takes a kind with fewer than 20 cards in the window at its unknown pace", () => {
    expect(paceOf([studyDay({ reviews: 19, firsts: 20 })])).toEqual({
      reviewMs: unknownPace.reviewMs,
      firstMs: 8000,
    });
  });

  it("takes one review a day at least, however long a card takes", () => {
    expect(dailyReviews(dayLoad([studyDay({ reviewMs: 100_000 })], 9), 5)).toBe(3);
    expect(dailyReviews(dayLoad([studyDay({ reviewMs: 400_000 })], 9), 5)).toBe(1);
  });

  it("takes at least a millisecond a card, so answers of no time still give a day its cards", () => {
    const load = dayLoad([studyDay({ reviews: 20, firsts: 20, reviewMs: 0, firstMs: 0 })], 0);
    expect(load.pace).toEqual({ reviewMs: 1, firstMs: 1 });
    expect(dailyNewCards(load, 5)).toBe(60_000);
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
    load: dayLoad([], due),
    started: 0,
    ...fields,
  });

  it("takes today the new cards the minutes leave room for, less those started today", () => {
    // 20 min take 18 a day, of which 8 were started today; 70 left after today: four more days.
    expect(minutesPreview(plan({ started: 8, unstarted: 80 }), 20)).toEqual({
      fresh: 10,
      after: 4,
    });
  });

  it("puts due reviews first, so a backlog of them leaves no new card", () => {
    // 60 due reviews at 12 s take 12 minutes.
    expect(minutesPreview(plan({ due: 60, unstarted: 50 }), 10)).toEqual({
      fresh: 0,
      after: null,
    });
    // Control: five more minutes leave room for 3 min / 16 s.
    expect(minutesPreview(plan({ due: 60, unstarted: 50 }), 15).fresh).toBe(11);
  });

  it("takes no more than the cards left, and with none left counts no day", () => {
    expect(minutesPreview(plan({ unstarted: 7 }), 20)).toEqual({ fresh: 7, after: 0 });
    expect(minutesPreview(plan({ unstarted: 0 }), 20)).toEqual({ fresh: 0, after: null });
  });
});
