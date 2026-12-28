import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { type AheadCard, daysAhead } from "../days-ahead";
import { loadEngine } from "../engine";
import type { StudyDayTotal } from "../study-time";
import type { Model } from "../waiting-cards";

type Case = {
  name: string;
  now: string;
  /** Asia/Seoul where absent. */
  timeZone?: string;
  model?: Model;
  minutes: number;
  days: StudyDayTotal[];
  answered: boolean;
  cards: {
    count: number;
    memory: [number, number | null, number];
    last: string;
    due: string;
    left?: boolean;
  }[];
  unstarted: number;
  fresh: number;
  expect: number[];
};

// app/test/study/days_ahead_test.dart reads the same cases.
const file = path.join(
  import.meta.dirname,
  "../../../../../supabase/fixtures/study-day/ahead.json",
);
const { cases } = JSON.parse(readFileSync(file, "utf8")) as { cases: Case[] };

beforeAll(async () => {
  await loadEngine();
}, 30_000);

describe("the cards of the days ahead, from the fixture the app is tested on", () => {
  it.each(cases)("$name", (spec) => {
    const left = new Set<CardId>();
    const cards = spec.cards.flatMap((group, index) =>
      Array.from({ length: group.count }, (_, n): AheadCard => {
        const id = `${String(index)}-${String(n).padStart(3, "0")}` as CardId;
        if (group.left) left.add(id);
        const [stability, stabilityFast, difficulty] = group.memory;
        const lastReview = BigInt(Date.parse(group.last) / 1000);
        return {
          id,
          memory:
            stabilityFast === null
              ? { model: "fsrs6", stability, difficulty, lastReview }
              : { model: "fsrs7", stability, stabilityFast, difficulty, lastReview },
          due: Date.parse(group.due),
        };
      }),
    );

    expect(
      daysAhead({
        cards,
        unstarted: spec.unstarted,
        left: { reviews: left, fresh: spec.fresh },
        days: spec.days,
        answered: spec.answered,
        dailyMinutes: spec.minutes,
        model: spec.model ?? "fsrs7",
        now: Date.parse(spec.now),
        timeZone: spec.timeZone ?? "Asia/Seoul",
      }),
    ).toEqual(spec.expect);
  });
});
