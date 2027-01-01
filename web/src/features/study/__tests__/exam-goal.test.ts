import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { examCardsOf } from "../exam-cards";
import {
  type ExamCard,
  type ExamCards,
  type ExamDay,
  examGoalOf,
  type ExamPlan,
  examPlanOf,
} from "../exam-goal";
import type { StudyDayTotal } from "../study-time";
import type { Model } from "../waiting-cards";

// What an exam asks of the days until it, on the shared fixture
// supabase/fixtures/study-day/exam.json, which app/test/study/exam_goal_test.dart reads too, so the
// phone and the web count it alike.

type Fixture = {
  cases: {
    name: string;
    model: Model;
    daysLeft: number;
    savedDaysLeft: number;
    days: [number, StudyDayTotal][];
    savedDays?: [number, StudyDayTotal][];
    unstarted: number;
    started: (ExamCard & { count: number })[];
    plan: ExamPlan;
    day: ExamDay;
  }[];
  counts: {
    name: string;
    timeZone: string;
    start: string;
    cards: string[];
    states: [string, string, string][];
    history: Record<string, string[]>;
    expect: ExamCards;
  }[];
};

const { cases, counts } = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../../supabase/fixtures/study-day/exam.json"),
    "utf8",
  ),
) as Fixture;

describe("an exam", () => {
  it.each(cases)("$name", (spec) => {
    const days = spec.days.flatMap(([count, day]) => Array.from({ length: count }, () => day));
    const cards = {
      unstarted: spec.unstarted,
      started: spec.started.flatMap(({ count, dueIn, interval }) =>
        Array.from({ length: count }, () => ({ dueIn, interval })),
      ),
    };
    const { daysLeft, savedDaysLeft, model } = spec;
    const savedDays = spec.savedDays
      ? spec.savedDays.flatMap(([count, day]) => Array.from({ length: count }, () => day))
      : days;
    expect(examPlanOf(days, { daysLeft, cards, model })).toEqual(spec.plan);
    expect(examGoalOf(days, { daysLeft, savedDaysLeft, savedDays, cards, model })).toEqual(
      spec.day,
    );
  });
});

describe("the cards an exam counts", () => {
  it.each(counts)("$name", (spec) => {
    const states = Object.fromEntries(
      spec.states.map(([id, last, due]) => [
        id,
        { lastReview: Date.parse(last), due: Date.parse(due) },
      ]),
    );
    const history = Object.fromEntries(
      Object.entries(spec.history).map(([id, times]) => [
        id,
        times.map((at) => ({ answer: "know" as const, at: Date.parse(at) })),
      ]),
    );
    expect(
      examCardsOf(spec.cards as CardId[], {
        states,
        history,
        start: Date.parse(spec.start),
        timeZone: spec.timeZone,
      }),
    ).toEqual(spec.expect);
  });
});
