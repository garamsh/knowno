import { readFileSync } from "node:fs";
import path from "node:path";

import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { cardRow, deckRow, reviewRow, uuidOf } from "@/testing/library";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import type { Answer } from "../answer-write";
import { recordAnswer } from "../record-answer";

// What answers leave stored, on answer-outcomes.json, whose rows the code from before the daily
// minutes went computed: which cards are studied changed, and what an answer does to one did not.

vi.mock("next/headers", () => import("@/testing/next-headers"));

type Case = {
  name: string;
  /** The account's model, FSRS-7 without one. */
  model?: 6;
  /** The answers stored before, and those then given: the time, the answer and its fuzz factor. */
  stored: [string, Answer, number][];
  given: [string, Answer, number][];
  reviews: unknown[];
  memory: unknown;
};

const cases = JSON.parse(
  readFileSync(path.join(import.meta.dirname, "answer-outcomes.json"), "utf8"),
) as Case[];

describe("an answer stores what it did before the daily minutes went", () => {
  let postgrest: FakePostgrest;
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.seed("cards", cardRow("card", "deck", "chat"));
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  it.each(cases)("$name", async ({ model, stored, given, reviews, memory }) => {
    if (model) postgrest.seed("schedule_models", { since: "2025-01-01T00:00:00Z", model });
    stored.forEach(([at, answer, fuzz], index) => {
      postgrest.seed("reviews", {
        ...reviewRow(uuidOf(`stored${String(index)}`), "card", Date.parse(at), 1000),
        rating: answer === "know" ? "good" : "again",
        fuzz_factor: fuzz,
      });
    });
    for (const [index, [at, answer, fuzzFactor]] of given.entries()) {
      const reviewedAt = Date.parse(at);
      vi.setSystemTime(reviewedAt);
      const result = await recordAnswer({
        cardId: uuidOf("card") as never,
        review: {
          id: uuidOf(`given${String(index)}`),
          answer,
          reviewedAt,
          durationMs: 4000,
          fuzzFactor,
        },
        change: "answer",
        editedAt: reviewedAt,
      });
      expect(result.saved).toBe(true);
    }

    expect(
      postgrest.rows.reviews.map(({ rating, reviewed_at, duration_ms, fuzz_factor }) => ({
        rating,
        reviewed_at,
        duration_ms,
        fuzz_factor,
      })),
    ).toEqual(reviews);
    const [row] = postgrest.rows.card_memories;
    expect({
      model: row?.model,
      stability: row?.stability,
      stability_fast: row?.stability_fast,
      difficulty: row?.difficulty,
      last_review: row?.last_review,
      due: row?.due,
      review_count: row?.review_count,
    }).toEqual(memory);
  });
});
