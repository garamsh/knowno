import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import { stateOf } from "../card-memories";
import { loadServerEngine, scheduleOf, toSeconds } from "../engine-server";

// The memory and due time after each answer, on the shared fixture
// supabase/fixtures/study-day/same-answers.json, which app/test/study/same_answers_test.dart reads
// too. Its values were read from the app before the day's goal and order changed (ADR 0366): the
// same answers must go on giving them.

type Case = {
  name: string;
  models: [string, 6 | 7][];
  answers: {
    at: string;
    known: boolean;
    fuzz: number | null;
    stability: number;
    stabilityFast: number | null;
    difficulty: number;
    due: string;
  }[];
};

const cases = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../../supabase/fixtures/study-day/same-answers.json"),
    "utf8",
  ),
) as Case[];

beforeAll(loadServerEngine);

describe("the same answers give the same memory and due time", () => {
  it.each(cases)("$name", ({ models, answers }) => {
    const given = answers.map(({ at, known, fuzz }) => ({
      answer: known ? ("know" as const) : ("dontKnow" as const),
      at: toSeconds(Date.parse(at)),
      fuzzFactor: fuzz,
    }));
    const changes = models.map(([since, model]) => ({
      since: toSeconds(Date.parse(since)),
      model: model === 6 ? ("fsrs6" as const) : ("fsrs7" as const),
    }));
    for (const [index, expected] of answers.entries()) {
      const outcome = scheduleOf(given.slice(0, index + 1), changes);
      if ("error" in outcome || !outcome.schedule) throw new Error("the engine schedules it");
      const { memory } = outcome.schedule;
      const near = (value: number) => expect.closeTo(value, 9) as number;
      expect({
        ...stateOf(outcome.schedule),
        stability: memory.stability,
        stabilityFast: memory.model === "fsrs7" ? memory.stabilityFast : null,
        difficulty: memory.difficulty,
      }).toMatchObject({
        lastReview: Date.parse(expected.at),
        due: Date.parse(expected.due),
        stability: near(expected.stability),
        stabilityFast: expected.stabilityFast === null ? null : near(expected.stabilityFast),
        difficulty: near(expected.difficulty),
      });
    }
  });
});
