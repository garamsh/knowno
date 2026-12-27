import { http, HttpResponse } from "msw";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import type { CardId } from "@/features/decks";
import { createClient } from "@/supabase/server";
import { cardRow, day, deckRow, reviewRow, start, uuidOf } from "@/testing/library";
import { supabaseUrl, testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { cardsPerRequest, readCardStates, refreshMemory } from "../card-memories";

vi.mock("next/headers", () => import("@/testing/next-headers"));

const stalePage = "POST rpc/stale_card_memories";

describe("readCardStates", () => {
  let postgrest: FakePostgrest;
  const log = vi.spyOn(console, "error");
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    log.mockReset().mockImplementation(() => undefined);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    postgrest.seed("decks", deckRow("deck", "French"));
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  /** Seeds [count] cards answered a day before [start], the engine refusing those [refused] names. */
  function seedAnswered(count: number, refused: (index: number) => boolean = () => false) {
    for (let index = 0; index < count; index += 1) {
      const name = `card${String(index)}`;
      postgrest.seed("cards", cardRow(name, "deck", name));
      postgrest.seed("reviews", {
        ...reviewRow(`review${String(index)}`, name, start - day, 1000),
        rating: "good",
        // A factor from outside 0 to 1 is one the engine refuses.
        fuzz_factor: refused(index) ? 2 : 0.5,
      });
    }
  }

  async function read() {
    const states = await readCardStates(await createClient(), testUser.id);
    if ("failure" in states) throw new Error(states.failure);
    return states.states;
  }

  const requests = (name: string) => postgrest.requests.filter((request) => request === name);

  it("computes and stores a card without a memory, and computes nothing the next time", async () => {
    seedAnswered(1);
    const first = await read();
    const stored = postgrest.rows.card_memories;
    expect(stored).toHaveLength(1);
    expect(stored[0]).toMatchObject({ card_id: uuidOf("card0"), model: 7, review_count: 1 });
    expect(first).toEqual({
      [uuidOf("card0")]: {
        lastReview: start - day,
        due: Date.parse(String(stored[0]?.due)),
        fsrs7: {
          stability: stored[0]?.stability,
          stabilityFast: stored[0]?.stability_fast,
          difficulty: stored[0]?.difficulty,
        },
      },
    });

    postgrest.requests.length = 0;
    expect(await read()).toEqual(first);
    expect(postgrest.requests.toSorted()).toEqual(["GET card_memories", stalePage]);
  });

  it("computes a card again after a toggle and after the account's model changes, and keeps its due time across the change", async () => {
    seedAnswered(1);
    postgrest.seed("schedule_models", {
      since: new Date(start - 100 * day).toISOString(),
      model: 6,
    });
    const id = uuidOf("card0") as CardId;
    const six = (await read())[id];
    expect(postgrest.rows.card_memories[0]).toMatchObject({ model: 6, stability_fast: null });

    postgrest.seed("schedule_models", { since: new Date(start).toISOString(), model: 7 });
    const before = structuredClone(postgrest.rows.reviews);
    expect((await read())[id]).toEqual({
      ...six,
      fsrs7: {
        stability: expect.any(Number) as number,
        stabilityFast: expect.any(Number) as number,
        difficulty: expect.any(Number) as number,
      },
    });
    expect(postgrest.rows.card_memories[0]).toMatchObject({ model: 7 });
    expect(postgrest.rows.card_memories[0]?.stability_fast).not.toBeNull();
    expect(postgrest.rows.reviews).toEqual(before);

    const [review] = postgrest.rows.reviews.splice(0);
    postgrest.seed("reviews", { ...review, rating: "again" });
    expect((await read())[id]?.due).toBeLessThan(six?.due ?? 0);
  });

  it("goes past a full page of cards the engine refuses, once each, to the card after them", async () => {
    seedAnswered(cardsPerRequest + 1, () => true);
    const last = postgrest.rows.cards
      .map((row) => String(row.id))
      .toSorted()
      .at(-1);
    const kept = postgrest.rows.reviews.find((row) => row.card_id === last);
    if (kept) kept.fuzz_factor = 0.5;

    expect(Object.keys(await read())).toEqual([last]);
    // The first page is read twice, the second once.
    expect(requests(stalePage)).toHaveLength(3);
    expect(postgrest.rows.card_memories).toHaveLength(1);
    expect(log).toHaveBeenCalledTimes(cardsPerRequest);
  });

  it("shows every card of an account the server stores nothing for, and sends no second page after a refusal", async () => {
    seedAnswered(cardsPerRequest + 1);
    let sent = 0;
    server.use(
      http.post(`${supabaseUrl}/rest/v1/card_memories`, () => {
        sent += 1;
        return HttpResponse.json({ code: "42501", message: "row-level security" }, { status: 403 });
      }),
    );

    expect(Object.keys(await read())).toHaveLength(cardsPerRequest + 1);
    expect(sent).toBe(1);
    expect(postgrest.rows.card_memories).toHaveLength(0);
  });

  // The memory computed first is stored last, over the changed answer's own.
  it.each(["a page's read", "an answer's save"])(
    "computes again a card whose answer changed between %s and its store",
    async (by) => {
      seedAnswered(1);
      const id = uuidOf("card0") as CardId;
      const known = (await read())[id];
      postgrest.rows.card_memories = [];
      let stores = 0;
      server.use(
        http.post(`${supabaseUrl}/rest/v1/card_memories`, () => {
          stores += 1;
          if (stores > 1) return;
          const [review] = postgrest.rows.reviews.splice(0);
          postgrest.seed("reviews", { ...review, rating: "again" });
        }),
      );

      if (by === "a page's read") await read();
      else await refreshMemory(await createClient(), testUser.id, id);

      expect(stores).toBe(2);
      const due = Date.parse(String(postgrest.rows.card_memories[0]?.due));
      expect(due).toBeLessThan(known?.due ?? 0);
      expect((await read())[id]?.due).toBe(due);
    },
  );

  it("stores a card's state for installed apps again where its answer changed before the store", async () => {
    seedAnswered(1);
    const id = uuidOf("card0") as CardId;
    const refresh = async () => refreshMemory(await createClient(), testUser.id, id);
    await refresh();
    const known = Date.parse(String(postgrest.rows.card_states[0]?.due));
    let stores = 0;
    server.use(
      http.post(`${supabaseUrl}/rest/v1/card_states`, () => {
        stores += 1;
        if (stores > 1) return;
        const [review] = postgrest.rows.reviews.splice(0);
        postgrest.seed("reviews", { ...review, rating: "again" });
      }),
      // The memory's own store must not be what makes the state be stored again.
      http.post(`${supabaseUrl}/rest/v1/card_memories`, () =>
        HttpResponse.json({ code: "42501" }, { status: 403 }),
      ),
    );

    await refresh();
    expect(stores).toBe(2);
    expect(Date.parse(String(postgrest.rows.card_states[0]?.due))).toBeLessThan(known);
  });

  it("neither reads nor writes card_states for a page", async () => {
    seedAnswered(2);
    await read();
    expect(postgrest.rows.card_memories).toHaveLength(2);
    expect(postgrest.requests.filter((request) => request.includes("card_states"))).toEqual([]);
  });

  it("keeps the pages stored before a page that fails, and goes on from them", async () => {
    seedAnswered(cardsPerRequest + 1);
    let pages = 0;
    server.use(
      http.post(`${supabaseUrl}/rest/v1/rpc/stale_card_memories`, () => {
        pages += 1;
        // The first page is read twice.
        return pages === 3 ? HttpResponse.json({ code: "57014" }, { status: 500 }) : undefined;
      }),
    );

    expect(await readCardStates(await createClient(), testUser.id)).toHaveProperty("failure");
    expect(postgrest.rows.card_memories).toHaveLength(cardsPerRequest);
    expect(Object.keys(await read())).toHaveLength(cardsPerRequest + 1);
    expect(postgrest.rows.card_memories).toHaveLength(cardsPerRequest + 1);
  });
});
