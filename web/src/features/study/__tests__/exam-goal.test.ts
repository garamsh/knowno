import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import { type ExamCard, type ExamDay, examGoalOf, type ExamPlan, examPlanOf } from "../exam-goal";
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
    unstarted: number;
    started: (ExamCard & { count: number })[];
    plan: ExamPlan;
    day: ExamDay;
  }[];
};

const { cases } = JSON.parse(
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
    expect(examPlanOf(days, { daysLeft, cards, model })).toEqual(spec.plan);
    expect(examGoalOf(days, { daysLeft, savedDaysLeft, cards, model })).toEqual(spec.day);
  });
});
