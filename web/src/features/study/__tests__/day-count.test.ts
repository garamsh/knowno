import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import type { Answer } from "../answer-write";
import { dayCountOf, holdsMissed } from "../day-count";

// supabase/fixtures/study-day/count.json, which app/test/study/day_count_test.dart reads too.

type Case = {
  name: string;
  answers: [string, Answer][];
  goal: number;
  filled: boolean;
  drawn: string[];
  finished: string[];
  holds: boolean;
};

const root = path.join(import.meta.dirname, "../../../../..");
const { cases } = JSON.parse(
  readFileSync(path.join(root, "supabase/fixtures/study-day/count.json"), "utf8"),
) as { cases: Case[] };

describe("the cards of a study day", () => {
  it.each(cases)("$name", ({ answers, goal, filled, drawn, finished, holds }) => {
    const count = dayCountOf(answers.map(([card, answer]) => ({ cardId: card as CardId, answer })));
    expect([...count.drawn].sort()).toEqual([...drawn].sort());
    expect([...count.finished].sort()).toEqual([...finished].sort());
    expect(
      holdsMissed({ drawn: count.drawn.size, finished: count.finished.size, goal, filled }),
    ).toBe(holds);
  });
});
