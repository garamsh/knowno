import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { type DailyGoal, dailyGoalOf, type DueCounts, dueCountsOf } from "../daily-goal";
import type { StudyDayTotal } from "../study-time";
import type { Model } from "../waiting-cards";

// The goal the app sets for a study day, on the shared fixture
// supabase/fixtures/study-day/goal.json, which app/test/study/daily_goal_test.dart reads too, so
// the phone and the web set one goal. A run of equal days is written once, after its length.

type Fixture = {
  goals: {
    name: string;
    model: Model;
    days: [number, StudyDayTotal][];
    due: DueCounts;
    unstarted: number;
    reachedAll: boolean;
    kept?: number;
    goal: DailyGoal;
  }[];
  counts: {
    name: string;
    timeZone: string;
    start: string;
    cards: [string, string][];
    answered: string[];
    before: [string, string][];
    due: DueCounts;
  }[];
};

const { goals, counts } = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../../supabase/fixtures/study-day/goal.json"),
    "utf8",
  ),
) as Fixture;

describe("the day's goal", () => {
  it.each(goals)("$name", ({ days, goal, due, unstarted, reachedAll, model, kept }) => {
    const each = days.flatMap(([count, day]) => Array.from({ length: count }, () => day));
    expect(dailyGoalOf(each, { due, unstarted, reachedAll, model, kept })).toEqual(goal);
  });
});

describe("the reviews a goal is counted from", () => {
  it.each(counts)("$name", ({ timeZone, start, cards, answered, before, due }) => {
    const states = Object.fromEntries(
      cards.map(([name, at]) => [name, { lastReview: 0, due: Date.parse(at) }]),
    );
    expect(
      dueCountsOf(states, {
        start: Date.parse(start),
        timeZone,
        answered: new Set(answered as CardId[]),
        before: Object.fromEntries(before.map(([name, due]) => [name, { due: Date.parse(due) }])),
      }),
    ).toEqual(due);
  });
});
