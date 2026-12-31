// @vitest-environment node
import { readFileSync } from "node:fs";
import path from "node:path";

import { expect, it } from "vitest";

import { mergeGoals } from "../mocks/postgrest";

type Copy = { goal: number; finished: number; met: boolean; updatedAt: string };

const cases = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../supabase/fixtures/study-goals/day-merge.json"),
    "utf8",
  ),
) as { name: string; stored: Copy; saved: Copy; kept: Copy }[];

const row = ({ updatedAt, ...copy }: Copy) => ({
  day: "2026-12-01",
  ...copy,
  updated_at: updatedAt,
});

it.each(cases)("merges a study day as the server does: $name", ({ stored, saved, kept }) => {
  expect(mergeGoals(row(stored), row(saved))).toEqual(row(kept));
});
