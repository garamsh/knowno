import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import {
  type AskDay,
  reviewLimitOf,
  timeAskOf,
  type TimeAsk,
  type TimeBasis,
  type TimeDay,
  timeDayOf,
  type TimePreview,
  timePreviewOf,
} from "../time-goal";

// supabase/fixtures/study-day/time-goal.json, which app/test/study/time_goal_test.dart reads too.
const fixture = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../../supabase/fixtures/study-day/time-goal.json"),
    "utf8",
  ),
) as {
  days: {
    name: string;
    minutes: number;
    basis: TimeBasis;
    limit: number;
    day: TimeDay;
    preview: TimePreview;
  }[];
  asks: {
    name: string;
    chosen: number;
    days: (AskDay & { times: number })[];
    due: number;
    limit: number;
    ask: TimeAsk | null;
  }[];
};

describe("the day a picked time makes", () => {
  it.each(fixture.days)("$name", ({ minutes, basis, limit, day, preview }) => {
    expect(reviewLimitOf(minutes, basis.pace)).toBe(limit);
    expect(timeDayOf(minutes, basis)).toEqual(day);
    expect(timePreviewOf(minutes, basis)).toEqual(preview);
  });
});

describe("the ask about the picked time", () => {
  it.each(fixture.asks)("$name", ({ chosen, days, due, limit, ask }) => {
    const studied = days.flatMap(({ times, ...day }) => Array.from({ length: times }, () => day));
    expect(timeAskOf(chosen, studied, { due, limit })).toEqual(ask);
  });
});
