import { readFileSync } from "node:fs";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vitest";

import { loadServerEngine, recallAt, scheduleOf, toMilliseconds } from "../engine-server";

// The engine as the server runs it, against the reference values `engine/tests` and the app's
// `engine_bridge_test.dart` hold the engine to, so the web and the app give one answer.

type Step = {
  fuzz_factor?: number | null;
  rating: number;
  at: number;
  stability: number;
  stability_fast: number;
  difficulty: number;
  retrievability: number | null;
  due: number;
  interval: number;
};
type Sequence = { name: string; seed?: number; reviews: Step[] };

function fixture<Key extends string>(file: string): Record<Key, Sequence[]> {
  const folder = path.join(import.meta.dirname, "../../../../../engine/tests/fixtures");
  return JSON.parse(readFileSync(path.join(folder, file), "utf8")) as Record<Key, Sequence[]>;
}

/** The sequences the app's two buttons can give, 1 as 모른다 and 3 as 안다. */
const twoButtons = (sequences: Sequence[]) =>
  sequences.filter(({ reviews }) => reviews.every(({ rating }) => rating === 1 || rating === 3));

const answersOf = (reviews: Step[]) =>
  reviews.map(({ rating, at, fuzz_factor: fuzzFactor }) => ({
    answer: rating === 3 ? ("know" as const) : ("dontKnow" as const),
    at: BigInt(at),
    fuzzFactor: fuzzFactor ?? null,
  }));

function near(actual: number, reference: number, tolerance: number, what: string) {
  expect(Math.abs((actual - reference) / reference), what).toBeLessThanOrEqual(tolerance);
}

const day = 86_400;

beforeAll(loadServerEngine);

describe("the engine on the server", () => {
  it("gives every step of py-fsrs's FSRS-6 reference, fuzz included, for an account on FSRS-6", () => {
    const sequences = twoButtons(fixture<"fuzzed_sequences">("reference.json").fuzzed_sequences);
    let checked = 0;
    for (const { name, seed, reviews } of sequences) {
      for (const [index, step] of reviews.entries()) {
        const what = `${name} ${String(seed)}, answer ${String(index + 1)}`;
        const given = scheduleOf(answersOf(reviews.slice(0, index + 1)), [
          { since: 0n, model: "fsrs6" },
        ]);
        if ("error" in given || given.schedule?.memory.model !== "fsrs6") throw new Error(what);
        const { memory, due } = given.schedule;
        near(memory.stability, step.stability, 1e-9, what);
        near(memory.difficulty, step.difficulty, 1e-9, what);
        expect([Number(memory.lastReview), Number(due)], what).toEqual([step.at, step.due]);
        checked += 1;
      }
    }
    expect(checked).toBeGreaterThan(20);
  });

  it("gives every step of fsrs-rs's FSRS-7 reference for an account never on another model", () => {
    const sequences = twoButtons(fixture<"sequences">("reference-fsrs7.json").sequences);
    let checked = 0;
    for (const { name, reviews } of sequences) {
      for (const [index, step] of reviews.entries()) {
        const what = `${name}, answer ${String(index + 1)}`;
        const given = scheduleOf(answersOf(reviews.slice(0, index + 1)), []);
        if ("error" in given || given.schedule?.memory.model !== "fsrs7") throw new Error(what);
        const { memory, due } = given.schedule;
        // The tolerances of `engine/tests/reference_fsrs7.rs`.
        near(memory.stability, step.stability, 2e-3, what);
        near(memory.stabilityFast, step.stability_fast, 2e-3, what);
        near(memory.difficulty, step.difficulty, 2e-3, what);
        const interval = Math.max(step.interval, 1);
        expect(Math.abs((Number(due) - step.at) / day - interval), what).toBeLessThanOrEqual(
          0.5 + interval * 1e-4,
        );
        const next = reviews[index + 1];
        if (next && next.retrievability !== null) {
          const recall = recallAt(memory, next.at * 1000);
          if ("error" in recall) throw new Error(what);
          near(recall.recall, next.retrievability, 2e-3, what);
        }
        checked += 1;
      }
    }
    expect(checked).toBeGreaterThan(20);
  });

  it("returns a refused answer as its typed engine error, and null without an answer", () => {
    const at = (seconds: number) =>
      ({ answer: "know", at: BigInt(seconds), fuzzFactor: 0.5 }) as const;

    expect(scheduleOf([at(10 * day), at(10 * day - 1)], [])).toEqual({
      error: { kind: "reviewBeforeLastReview", lastReview: 864_000n, review: 863_999n },
    });
    expect(scheduleOf([], [])).toEqual({ schedule: null });
    // Control: an answer at the same second as the last is accepted.
    const accepted = scheduleOf([at(10 * day), at(10 * day)], []);
    if ("error" in accepted || !accepted.schedule) throw new Error("refused");
    expect(toMilliseconds(accepted.schedule.memory.lastReview)).toBe(10 * day * 1000);
  });
});
