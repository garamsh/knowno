import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { type AheadCard, daysAhead } from "../days-ahead";
import { loadEngine } from "../engine";
import { studyDayStart } from "../queue";
import type { StudyDayTotal } from "../study-time";
import type { Model } from "../waiting-cards";

type Case = {
  name: string;
  now: string;
  /** Asia/Seoul where absent. */
  timeZone?: string;
  model?: Model;
  days: (StudyDayTotal & { count: number })[];
  reviewed: number;
  /** The cards never answered; none where absent. */
  unstarted?: number;
  studyMinutes?: number;
  cards: {
    count: number;
    memory: [number, number | null, number];
    last: string;
    due: string;
    left?: boolean;
    exam?: boolean;
  }[];
  exam?: {
    daysLeft: number;
    savedDaysLeft: number;
    unstarted: number;
    head: { reviews: number; fresh: number };
  };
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
    const theirs = new Set<CardId>();
    const cards = spec.cards.flatMap((group, index) =>
      Array.from({ length: group.count }, (_, n): AheadCard => {
        const id = `${String(index)}-${String(n).padStart(3, "0")}` as CardId;
        if (group.left) left.add(id);
        if (group.exam) theirs.add(id);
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

    // Of the cards answered today, the `reviewed` first were due as it started, and the rest were
    // started in it.
    const timeZone = spec.timeZone ?? "Asia/Seoul";
    const start = studyDayStart(Date.parse(spec.now), timeZone);
    const answered = cards.filter(({ memory }) => Number(memory.lastReview) * 1000 >= start);

    expect(
      daysAhead({
        cards,
        left,
        before: Object.fromEntries(
          answered.slice(0, spec.reviewed).map(({ id }) => [id, { due: start }]),
        ),
        startedToday: answered.length - spec.reviewed,
        unstarted: spec.unstarted ?? 0,
        days: spec.days.flatMap(({ count, ...day }) => Array.from({ length: count }, () => day)),
        model: spec.model ?? "fsrs7",
        now: Date.parse(spec.now),
        timeZone,
        studyMinutes: spec.studyMinutes,
        exam: spec.exam && {
          on: {
            deckIds: [],
            daysLeft: spec.exam.daysLeft,
            savedDaysLeft: spec.exam.savedDaysLeft,
            savedDays: [],
          },
          cards: theirs,
          unstarted: spec.exam.unstarted,
          head: spec.exam.head,
        },
      }),
    ).toEqual(spec.expect);
  });
});
