import { render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import type { CardId, DeckId } from "@/features/decks";
import { day, start, uuidOf } from "@/testing/library";
import { supabaseUrl, testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { answerSavedAt, subscribeAnswerSaved } from "../answer-saved";
import { StudyScreen } from "../components/study-screen";
import { recordAnswer } from "../record-answer";
import { saveAnswer } from "../save-answer";
import { loadEngine } from "../engine";
import init, { schedule } from "@/design/engine-wasm/knowno_engine_wasm.js";
import type { AnswerWrite } from "../answer-write";
import type { StudyCard } from "../session";
import { textContent } from "@/testing/content";

/** A day with no answer stored in it before the session. */
const noAnswerToday = {
  answers: [],
  met: false,
};

vi.mock("next/headers", () => import("@/testing/next-headers"));

const iso = (time: number) => new Date(time).toISOString();

const card: StudyCard = {
  id: uuidOf("c1") as CardId,
  deckId: "d1" as DeckId,
  front: [textContent("chat")],
  back: [textContent("cat")],
  createdAt: start - day,
  text: { front: "chat", back: "cat" },
  frontLength: 4,
};

type Given = { answer: "know" | "dontKnow"; at: number; fuzzFactor: number };

/**
 * The columns the engine's module gives a card of [answers] under [models], called directly rather
 * than through the app's own wrapper.
 */
async function expected(
  answers: Given[],
  models: { since: number; model: "fsrs6" | "fsrs7" }[] = [],
) {
  await init();
  const seconds = (time: number) => BigInt(Math.trunc(time / 1000));
  const outcome = schedule(
    answers.map(({ answer, at, fuzzFactor }) => ({ answer, at: seconds(at), fuzzFactor })),
    models.map(({ since, model }) => ({ since: seconds(since), model })),
  );
  if ("error" in outcome || !outcome.ok) throw new Error("the engine gave no memory");
  const { memory, due } = outcome.ok;
  return {
    model: memory.model === "fsrs6" ? 6 : 7,
    stability: memory.stability,
    stability_fast: memory.model === "fsrs7" ? memory.stabilityFast : null,
    difficulty: memory.difficulty,
    last_review: iso(Number(memory.lastReview) * 1000),
    due: iso(Number(due) * 1000),
    review_count: answers.length,
  };
}

/** The `card_states` columns of [answers] to an app that computes with FSRS-6 alone. */
async function expectedState(answers: Given[]) {
  const six = await expected(answers, [{ since: 0, model: "fsrs6" }]);
  const { stability, difficulty, last_review, due } = six;
  return { stability, difficulty, last_review, due };
}

/** Seeds [given] as an answer to [card] stored before the test, under an id ending in [id]. */
function seedAnswer(postgrest: FakePostgrest, id: number, given: Given) {
  postgrest.seed("reviews", {
    id: `0192a6f0-0000-7000-8000-${String(id).padStart(12, "0")}`,
    card_id: card.id,
    rating: given.answer === "know" ? "good" : "again",
    reviewed_at: iso(given.at),
    duration_ms: 1000,
    fuzz_factor: given.fuzzFactor,
    updated_at: iso(given.at),
  });
}

/** The stored fuzz factor of the session's only answer, the last stored. */
function storedFactor(postgrest: FakePostgrest): number {
  const factor = postgrest.rows.reviews.at(-1)?.fuzz_factor;
  if (typeof factor !== "number") throw new Error("the review carries no fuzz factor");
  return factor;
}

beforeAll(loadEngine);

describe("recordAnswer", () => {
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  it("refuses a card id that is not a uuid and writes nothing, and stores the same answer under its uuid", async () => {
    const postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    const answer = (cardId: string) =>
      recordAnswer({
        cardId: cardId as CardId,
        review: {
          id: "0192a6f0-0000-7000-8000-000000000001",
          answer: "know",
          reviewedAt: start,
          durationMs: 1000,
          fuzzFactor: 0.5,
        },
        change: "answer",
        editedAt: start,
      });

    expect(await answer("c1")).toMatchObject({ saved: false });
    expect([postgrest.rows.reviews, postgrest.rows.card_memories]).toEqual([[], []]);
    // Control: the same answer to the card's uuid is stored, and the result carries the server's
    // time of the store, not the answer's.
    vi.setSystemTime(start + 60_000);
    expect(await answer(uuidOf("c1"))).toEqual({ saved: true, savedAt: start + 60_000 });
    expect(postgrest.rows.card_memories.map((row) => row.card_id)).toEqual([uuidOf("c1")]);
  });

  it("stores the answer a tab opened before ADR 0287 sends and computes the memory itself, not from the state sent", async () => {
    const postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    const earlier: Given = { answer: "know", at: start - 40 * day, fuzzFactor: 0.25 };
    seedAnswer(postgrest, 1, earlier);
    const id = "0192a6f0-0000-7000-8000-000000000002";
    const review = { id, reviewedAt: start, durationMs: 1000, fuzzFactor: 0.75 };
    // What such a tab sends: the FSRS-6 states it holds and the ids it scheduled from.
    const old = (answer: "know" | "dontKnow", change: "answer" | "toggle", editedAt: number) => ({
      cardId: card.id,
      review: { ...review, answer },
      change,
      state: { stability: 3, difficulty: 5, lastReview: start, due: start + 3 * day },
      before: { stability: 2, difficulty: 5, lastReview: start - 40 * day, due: start },
      history: [id],
      editedAt,
    });

    for (const [answer, change, at] of [
      ["dontKnow", "answer", start],
      ["know", "toggle", start + 1000],
    ] as const) {
      expect(await recordAnswer(old(answer, change, at))).toMatchObject({ saved: true });
      expect(postgrest.rows.reviews.find((row) => row.id === id)).toMatchObject({
        rating: answer === "know" ? "good" : "again",
        reviewed_at: iso(start),
        fuzz_factor: 0.75,
      });
      const answers = [earlier, { answer, at: start, fuzzFactor: 0.75 }];
      expect(postgrest.rows.card_memories).toEqual([
        expect.objectContaining(await expected(answers)),
      ]);
      // The account runs FSRS-7, and the state of an installed app is FSRS-6's all the same.
      expect(postgrest.rows.card_states).toEqual([
        expect.objectContaining({ card_id: card.id, ...(await expectedState(answers)) }),
      ]);
    }
  });

  it("schedules by the model of the account when the answer was given", async () => {
    const given: Given = { answer: "know", at: start, fuzzFactor: 0.5 };
    const store = async (models: { since: number; model: "fsrs6" | "fsrs7" }[]) => {
      const postgrest = new FakePostgrest();
      server.use(...postgrest.handlers);
      for (const { since, model } of models) {
        postgrest.seed("schedule_models", { since: iso(since), model: model === "fsrs6" ? 6 : 7 });
      }
      const written = await recordAnswer({
        cardId: card.id,
        review: {
          id: "0192a6f0-0000-7000-8000-000000000001",
          answer: "know",
          reviewedAt: start,
          durationMs: 1000,
          fuzzFactor: 0.5,
        },
        change: "answer",
        editedAt: start,
      });
      expect(written).toMatchObject({ saved: true });
      expect(postgrest.rows.card_memories).toEqual([
        expect.objectContaining(await expected([given], models)),
      ]);
      return postgrest.rows.card_memories[0];
    };

    const held = [{ since: start - 100 * day, model: "fsrs6" }] as const;
    expect(await store([])).toMatchObject({ model: 7 });
    expect(await store([...held])).toMatchObject({ model: 6, stability_fast: null });
    // Turned on after the answer: the memory is FSRS-7's and the due time FSRS-6's.
    const turned = await store([...held, { since: start + 1000, model: "fsrs7" }]);
    expect(turned).toMatchObject({ model: 7, due: (await expected([given], [...held])).due });
  });

  it("counts the answer as saved when its memory cannot be stored", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => undefined);
    const postgrest = new FakePostgrest();
    server.use(
      http.post(`${supabaseUrl}/rest/v1/card_memories`, () =>
        HttpResponse.json({ code: "42501", message: "row-level security" }, { status: 403 }),
      ),
      ...postgrest.handlers,
    );
    const review = {
      id: "0192a6f0-0000-7000-8000-000000000001",
      answer: "know" as const,
      reviewedAt: start,
      durationMs: 1000,
      fuzzFactor: 0.5,
    };
    expect(
      await recordAnswer({ cardId: card.id, review, change: "answer", editedAt: start }),
    ).toMatchObject({ saved: true });
    expect(postgrest.rows.reviews).toHaveLength(1);
    expect(postgrest.rows.card_memories).toHaveLength(0);
    expect(log).toHaveBeenCalledWith(expect.stringContaining("card memories were not stored"));
    expect(postgrest.rows.card_states).toHaveLength(1);
    log.mockRestore();
  });

  it("counts the answer as saved when its state for installed apps cannot be stored, and the card's next answer stores it over both", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => undefined);
    const postgrest = new FakePostgrest();
    let refusing = true;
    server.use(
      http.post(`${supabaseUrl}/rest/v1/card_states`, () =>
        refusing ? HttpResponse.json({ code: "57014" }, { status: 500 }) : undefined,
      ),
      ...postgrest.handlers,
    );
    const given: Given[] = [
      { answer: "know", at: start - 5 * day, fuzzFactor: 0.25 },
      { answer: "dontKnow", at: start, fuzzFactor: 0.75 },
    ];
    const save = ({ answer, at, fuzzFactor }: Given, id: number) =>
      recordAnswer({
        cardId: card.id,
        review: {
          id: `0192a6f0-0000-7000-8000-00000000000${String(id)}`,
          answer,
          reviewedAt: at,
          durationMs: 1000,
          fuzzFactor,
        },
        change: "answer",
        editedAt: at,
      });
    const [first, second] = given as [Given, Given];

    expect(await save(first, 1)).toMatchObject({ saved: true });
    expect(postgrest.rows.card_states).toEqual([]);
    expect(postgrest.rows.card_memories).toHaveLength(1);
    expect(log).toHaveBeenCalledWith(expect.stringContaining("a card state was not stored"));

    refusing = false;
    expect(await save(second, 2)).toMatchObject({ saved: true });
    expect(postgrest.rows.card_states).toEqual([
      expect.objectContaining(await expectedState(given)),
    ]);
    log.mockRestore();
  });
});

describe("saveAnswer", () => {
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  it("records a stored answer at the server's time for the pages that show study state, and not a refused one", async () => {
    const postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    const heard = vi.fn();
    const stop = subscribeAnswerSaved(heard);
    const review = {
      id: "0192a6f0-0000-7000-8000-000000000003",
      answer: "know" as const,
      reviewedAt: start,
      durationMs: 1000,
      fuzzFactor: 0.5,
    };
    const write = (cardId: string) =>
      saveAnswer({
        cardId: cardId as CardId,
        review,
        change: "answer",
        editedAt: start,
      });

    expect(await write("c1")).toMatchObject({ saved: false });
    expect(heard).not.toHaveBeenCalled();
    // Control: the same answer to the card's uuid is stored, and recorded once.
    expect(await write(uuidOf("c1"))).toMatchObject({ saved: true });
    expect(heard).toHaveBeenCalledTimes(1);
    expect(answerSavedAt()).toBe(start);
    stop();
  });

  // The session read the card before an answer given to it in another tab or on the phone.
  it.each<[string, Given[]]>([
    ["a card reviewed before", [{ answer: "know", at: start - 40 * day, fuzzFactor: 0.5 }]],
    ["a new card", []],
  ])(
    "schedules %s from every answer stored since the session read it, and again on a toggle",
    async (_, before) => {
      const postgrest = new FakePostgrest();
      server.use(...postgrest.handlers);
      for (const [index, given] of before.entries()) seedAnswer(postgrest, index + 1, given);
      const review = {
        id: "0192a6f0-0000-7000-8000-000000000005",
        reviewedAt: start,
        durationMs: 1000,
        fuzzFactor: 0.75,
      };
      const write = (
        answer: AnswerWrite["review"]["answer"],
        change: AnswerWrite["change"],
        editedAt: number,
      ) => saveAnswer({ cardId: card.id, review: { ...review, answer }, change, editedAt });
      const own = (answer: Given["answer"]): Given => ({ answer, at: start, fuzzFactor: 0.75 });
      // Control: with no other answer stored since, only those the session knew count.
      expect(await write("dontKnow", "answer", start)).toMatchObject({ saved: true });
      const alone = await expected([...before, own("dontKnow")]);
      expect(postgrest.rows.card_memories).toEqual([expect.objectContaining(alone)]);

      const elsewhere: Given = { answer: "know", at: start - 60_000, fuzzFactor: 0.25 };
      seedAnswer(postgrest, 4, elsewhere);
      // The first send is retried, as after a lost reply; then the answer is toggled.
      for (const [answer, change, at] of [
        ["dontKnow", "answer", start],
        ["know", "toggle", start + 1000],
      ] as const) {
        expect(await write(answer, change, at)).toMatchObject({ saved: true });
        const all = await expected([...before, elsewhere, own(answer)]);
        expect(all.stability).not.toBe(alone.stability);
        expect(postgrest.rows.card_memories).toEqual([expect.objectContaining(all)]);
      }
      expect(postgrest.rows.reviews).toHaveLength(before.length + 2);
    },
  );
});

describe("a study session's writes", () => {
  let postgrest: FakePostgrest;
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  it("writes one review per answer, and the server the memory the engine computes", async () => {
    // A long interval, so each fuzz factor gives its own due day.
    const earlier: Given = { answer: "know", at: start - 1000 * day, fuzzFactor: 0.5 };
    seedAnswer(postgrest, 1, earlier);
    const before = { lastReview: earlier.at, due: start - day };
    render(
      <StudyScreen
        nextCards={vi.fn()}
        loading={null}
        plan={{
          startedAt: start,
          cardless: false,
          version: "v1",
          day: { start: start - day / 2, end: start + day / 2 },
          // A new card after it, so that its answer does not end the session.
          queue: {
            cards: [card, { ...card, id: uuidOf("next") as CardId }],
            fresh: 1,
            backlog: false,
          },
          relearn: [],
          known: [],
          history: {},
          model: "fsrs6",
          earlier: null,
          more: [],
          unsent: 0,
          unsentDue: 0,
          target: { cards: 9, reviews: 0, reviewsDue: 0, head: { reviews: 0, fresh: 0 } },
          before: { [card.id]: before },
          goalDay: null,
          today: noAnswerToday,
          elsewhere: { drawn: 0, finished: 0 },
          knowing: { count: 0, unknownAhead: [] },
          cards: 0,
        }}
      />,
    );

    vi.setSystemTime(start + 4000);
    await userEvent.setup().keyboard("{ArrowRight}");

    await waitFor(() => {
      expect(postgrest.rows.card_memories).toHaveLength(1);
    });
    expect(postgrest.rows.reviews).toHaveLength(2);
    expect(postgrest.rows.reviews[1]).toMatchObject({
      user_id: testUser.id,
      card_id: uuidOf("c1"),
      rating: "good",
      reviewed_at: iso(start + 4000),
      duration_ms: 4000,
      updated_at: iso(start + 4000),
    });
    const given = {
      answer: "know",
      at: start + 4000,
      fuzzFactor: storedFactor(postgrest),
    } as const;
    expect(postgrest.rows.card_memories[0]).toMatchObject({
      user_id: testUser.id,
      card_id: uuidOf("c1"),
      ...(await expected([earlier, given])),
      updated_at: iso(start + 4000),
    });
    expect(Object.keys(postgrest.rows.card_memories[0] ?? {})).not.toContain("deleted_at");
  });

  it("writes each answer's review under a version 7 id in canonical lowercase form, stamped with the answer's time", async () => {
    // Version nibble 7 and variant 10xx (RFC 9562), lowercase, hyphenated.
    const v7 = /^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
    // Controls: the form refuses a v4 id, as crypto.randomUUID() makes, and an upper-case v7.
    expect("1b4e28ba-2fa1-4d2a-883f-0016d3cca427").not.toMatch(v7);
    expect("0195F2E8-4C00-7ABC-8DEF-0123456789AB").not.toMatch(v7);
    expect("0195f2e8-4c00-7abc-8def-0123456789ab").toMatch(v7);

    render(
      <StudyScreen
        nextCards={vi.fn()}
        loading={null}
        plan={{
          startedAt: start,
          cardless: false,
          version: "v1",
          day: { start: start - day / 2, end: start + day / 2 },
          queue: { cards: [card], fresh: 0, backlog: false },
          relearn: [],
          known: [],
          history: {},
          model: "fsrs6",
          earlier: null,
          more: [],
          unsent: 0,
          unsentDue: 0,
          target: { cards: 9, reviews: 0, reviewsDue: 0, head: { reviews: 0, fresh: 0 } },
          before: {},
          goalDay: null,
          today: noAnswerToday,
          elsewhere: { drawn: 0, finished: 0 },
          knowing: { count: 0, unknownAhead: [] },
          cards: 0,
        }}
      />,
    );
    vi.setSystemTime(start + 4000);
    await userEvent.setup().keyboard("{ArrowRight}");

    await waitFor(() => {
      expect(postgrest.rows.reviews).toHaveLength(1);
    });
    const id = postgrest.rows.reviews[0]?.id;
    expect(id).toMatch(v7);
    // Its first 48 bits are the milliseconds the answer was given at.
    expect(String(id).replaceAll("-", "").slice(0, 12)).toBe(
      (start + 4000).toString(16).padStart(12, "0"),
    );
  });

  it("schedules a new card's first answer from that answer alone", async () => {
    render(
      <StudyScreen
        nextCards={vi.fn()}
        loading={null}
        plan={{
          startedAt: start,
          cardless: false,
          version: "v1",
          day: { start: start - day / 2, end: start + day / 2 },
          queue: { cards: [card], fresh: 0, backlog: false },
          relearn: [],
          known: [],
          history: {},
          model: "fsrs6",
          earlier: null,
          more: [],
          unsent: 0,
          unsentDue: 0,
          target: { cards: 9, reviews: 0, reviewsDue: 0, head: { reviews: 0, fresh: 0 } },
          before: {},
          goalDay: null,
          today: noAnswerToday,
          elsewhere: { drawn: 0, finished: 0 },
          knowing: { count: 0, unknownAhead: [] },
          cards: 0,
        }}
      />,
    );

    vi.setSystemTime(start + 4000);
    await userEvent.setup().keyboard("{ArrowLeft}");

    await waitFor(() => {
      expect(postgrest.rows.card_memories).toHaveLength(1);
    });
    expect(postgrest.rows.reviews[0]).toMatchObject({ rating: "again", duration_ms: 4000 });
    const fuzzFactor = storedFactor(postgrest);
    expect(postgrest.rows.card_memories[0]).toMatchObject(
      await expected([{ answer: "dontKnow", at: start + 4000, fuzzFactor }]),
    );
  });

  it("rewrites a toggled answer by replaying it with its stored fuzz factor", async () => {
    // A long interval, so each fuzz factor gives its own due day.
    const earlier: Given = { answer: "know", at: start - 1000 * day, fuzzFactor: 0.5 };
    seedAnswer(postgrest, 1, earlier);
    const before = { lastReview: earlier.at, due: start - day };
    render(
      <StudyScreen
        nextCards={vi.fn()}
        loading={null}
        plan={{
          startedAt: start,
          cardless: false,
          version: "v1",
          day: { start: start - day / 2, end: start + day / 2 },
          // A new card after it, so that its answer does not end the session.
          queue: {
            cards: [card, { ...card, id: uuidOf("next") as CardId }],
            fresh: 1,
            backlog: false,
          },
          relearn: [],
          known: [],
          history: {},
          model: "fsrs6",
          earlier: null,
          more: [],
          unsent: 0,
          unsentDue: 0,
          target: { cards: 9, reviews: 0, reviewsDue: 0, head: { reviews: 0, fresh: 0 } },
          before: { [card.id]: before },
          goalDay: null,
          today: noAnswerToday,
          elsewhere: { drawn: 0, finished: 0 },
          knowing: { count: 0, unknownAhead: [] },
          cards: 0,
        }}
      />,
    );
    const user = userEvent.setup();
    const stateEditedAt = (at: number) => async () => {
      await waitFor(() => {
        expect(postgrest.rows.card_memories[0]?.updated_at).toBe(iso(at));
      });
    };
    const toggle = async (at: number) => {
      vi.setSystemTime(at);
      await user.click(
        within(screen.getByRole("complementary", { name: "이번 학습" })).getByRole("button"),
      );
      await stateEditedAt(at)();
    };
    const answeredAt = start + 2000;
    vi.setSystemTime(answeredAt);
    await user.keyboard("{ArrowRight}");
    await stateEditedAt(answeredAt)();
    const fuzzFactor = storedFactor(postgrest);
    const after = (answer: Given["answer"], factor = fuzzFactor) =>
      expected([earlier, { answer, at: answeredAt, fuzzFactor: factor }]);
    const known = await after("know");

    await toggle(start + 3000);
    expect(postgrest.rows.reviews).toHaveLength(2);
    expect(postgrest.rows.reviews[1]).toMatchObject({
      rating: "again",
      fuzz_factor: fuzzFactor,
      updated_at: iso(start + 3000),
    });
    expect(postgrest.rows.card_memories[0]).toMatchObject(await after("dontKnow"));

    await toggle(start + 4000);
    expect(postgrest.rows.reviews[1]).toMatchObject({ rating: "good", fuzz_factor: fuzzFactor });
    expect(postgrest.rows.card_memories[0]).toMatchObject(known);
    // Control: another factor schedules the answer to another day, so the stored one was used.
    const otherFactor = await after("know", (fuzzFactor + 0.5) % 1);
    expect(otherFactor.due).not.toBe(known.due);
  });
});
