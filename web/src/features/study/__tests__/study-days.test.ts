import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

import { bestStreakOf, dateAfter, type DayState, dayStates, streakOf } from "../study-days";

type Case = {
  name: string;
  today: string;
  goals: Record<string, [goal: number, finished: number, met: boolean]>;
  answered: string[];
  streak: number;
  best: number;
  week: (string | number)[];
};

/** The cases the phone and the server count too. */
const cases = JSON.parse(
  readFileSync("../supabase/fixtures/study-goals/streak.json", "utf8"),
) as Case[];

/** [state] as the fixture writes it. */
const named = (state: DayState) =>
  typeof state === "object" ? state.finished / state.goal : state;

/** The days a streak counts (ADR 0331). */
describe("the study days", () => {
  it("have cases to count", () => {
    expect(cases.length).toBeGreaterThan(0);
  });

  it.each(cases)("count $name", ({ today, goals, answered, streak, best, week }) => {
    const days = dayStates(
      new Map(
        Object.entries(goals).map(([day, [goal, finished, met]]) => [
          day,
          { day, goal, finished, met },
        ]),
      ),
      new Set(answered),
      dateAfter(today, -20),
      today,
    );
    expect(streakOf(days)).toBe(streak);
    expect(bestStreakOf(days)).toBe(best);
    expect(days.slice(-7).map(named)).toEqual(week);
  });

  it("step over a month's end and a change of offset by the date alone", () => {
    expect(dateAfter("2026-10-31", 1)).toBe("2026-11-01");
    expect(dateAfter("2027-03-01", -1)).toBe("2027-02-28");
  });
});
