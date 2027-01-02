import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import type { Answer } from "../answer-write";
import { knownCardsOf } from "../day-count";

// supabase/fixtures/study-day/known.json, which app/test/study/known_cards_test.dart reads too.

type When = "before" | "today";
type Due = "overdue" | "today" | "tomorrow" | "later";
type Case = {
  name: string;
  cards: string[];
  latest: Record<string, [Answer, When]>;
  due: Record<string, Due>;
  known: string[];
};

const root = path.join(import.meta.dirname, "../../../../..");
const { cases } = JSON.parse(
  readFileSync(path.join(root, "supabase/fixtures/study-day/known.json"), "utf8"),
) as { cases: Case[] };

const hour = 3_600_000;
const start = Date.parse("2026-10-14T04:00:00Z");
const end = start + 24 * hour;
const answered: Record<When, number> = { before: start - hour, today: start + hour };
// "tomorrow" is the first instant after the day.
const dueAt: Record<Due, number> = {
  overdue: start - hour,
  today: end - 1000,
  tomorrow: end,
  later: end + 72 * hour,
};

describe("the cards known", () => {
  it.each(cases)("$name", ({ cards, latest, due, known }) => {
    const counted = knownCardsOf(cards as CardId[], {
      latest: new Map(
        Object.entries(latest).map(([card, [answer, when]]) => [
          card as CardId,
          { answer, at: answered[when] },
        ]),
      ),
      due: Object.fromEntries(
        Object.entries(due).map(([card, when]) => [card, { due: dueAt[when] }]),
      ),
      start,
      end,
    });
    expect([...counted].sort()).toEqual(known);
  });
});
