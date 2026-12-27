import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import type { CardId } from "@/features/decks";
import { cardRow, day, deckRow, reviewRow, memoryRow, uuidOf } from "@/testing/library";
import { testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { loadEngine } from "../engine";
import { defaultAnswerMs } from "../queue";
import { readToday } from "../read-today";
import { dayPlanOf } from "../today-list";

vi.mock("next/headers", () => import("@/testing/next-headers"));

/** The reviews a day of 5 minutes takes at the pace while too few answers are stored. */
const todaysReviews = 30;
const minute = 60_000;
/** 09:00 UTC. */
const now = Date.UTC(2026, 9, 14, 9);

beforeAll(loadEngine);

describe("reviews past what a day takes", () => {
  let postgrest: FakePostgrest;
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.studySettings.set(testUser.id, {
      daily_minutes: 5,
      updated_at: new Date(now).toISOString(),
    });
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  const nameOf = (index: number) => `c${String(index).padStart(3, "0")}`;

  /** The names of the cards today takes at [at] of [names], in the order selected. */
  async function studies(names: string[], at: number): Promise<string[]> {
    vi.setSystemTime(at);
    const read = await readToday();
    if (!("today" in read)) throw new Error("the read succeeds");
    const cards = names.map((name, index) => ({
      id: uuidOf(name) as CardId,
      name,
      createdAt: index,
    }));
    const plan = dayPlanOf(cards, read.today.states, read.today.day, read.today.answers);
    return plan.selected.cards.map(({ name }) => name);
  }

  /** Stores "안다" to the card [name] at [at], due again a day later. */
  function answer(name: string, at: number) {
    postgrest.seed("reviews", reviewRow(`${name} ${String(at)}`, name, at, defaultAnswerMs));
    postgrest.rows.card_memories = postgrest.rows.card_memories.filter(
      (row) => row.card_id !== uuidOf(name),
    );
    postgrest.seed(
      "card_memories",
      memoryRow(
        name,
        { stability: 1, difficulty: 5, lastReview: at, due: at + day },
        postgrest.rows.reviews.filter((row) => row.card_id === uuidOf(name)).length,
      ),
    );
  }

  it("each come up though they pile up for days on end, the longest waiting first", async () => {
    // Thirty cards more fall due every day than the day before, and every card answered falls due
    // again the next day, so more than a day takes are due on every one.
    const perDay = 30;
    const names = Array.from({ length: perDay * 4 }, (_, index) => nameOf(index));
    postgrest.seed("cards", ...names.map((name) => cardRow(name, "deck", name)));
    names.forEach((name, index) => {
      const due = now - 4 * 60 * minute + Math.floor(index / perDay) * day;
      answer(name, due - day + (index % perDay) * minute);
    });
    const firstShown: string[] = [];
    for (let at = now; firstShown.length < names.length; at += day) {
      // A card that came back takes its turn too, so half of each day at least goes to the cards
      // not shown yet.
      expect((at - now) / day).toBeLessThan(Math.ceil((2 * names.length) / todaysReviews));
      const today = await studies(names, at);
      // None missed, a card takes less than that pace, so later days take more.
      expect(today.length).toBeGreaterThanOrEqual(todaysReviews);
      firstShown.push(...today.filter((name) => !firstShown.includes(name)).sort());
      today.forEach((name, index) => {
        answer(name, at + index * 1000);
      });
      vi.setSystemTime(at + minute);
    }
    expect(firstShown).toEqual(names);
  });

  it("leave their answers' time out of the day's, which counts each other answer up to 30 seconds", async () => {
    const names = Array.from({ length: 12 }, (_, index) => nameOf(index));
    postgrest.seed("cards", ...names.map((name) => cardRow(name, "deck", name)));
    names.forEach((name, index) => {
      const at = now - 60 * minute + index * minute;
      const seconds = index === 0 ? 60 : 10;
      postgrest.seed("reviews", reviewRow(name, name, at, seconds * 1000));
      postgrest.seed(
        "card_memories",
        memoryRow(name, { stability: 1, difficulty: 5, lastReview: at, due: at + day }, 1),
      );
    });
    vi.setSystemTime(now);
    const read = await readToday();
    if (!("today" in read)) throw new Error("the read succeeds");
    const { day: today, studiedMs } = read.today;
    expect(today.extra.size).toBeGreaterThan(0);
    expect(studiedMs).toBe(30_000 + (names.length - 1 - today.extra.size) * 10_000);
  });

  it("are the latest due of every deck, whichever deck is studied first", async () => {
    const names = Array.from({ length: todaysReviews + 12 }, (_, index) => nameOf(index));
    const early = names.slice(0, 20);
    const late = names.slice(20);
    postgrest.seed("decks", deckRow("other", "German"));
    postgrest.seed(
      "cards",
      ...early.map((name) => cardRow(name, "other", name)),
      ...late.map((name) => cardRow(name, "deck", name)),
    );
    names.forEach((name, index) => {
      answer(name, now - 2 * day + index * minute);
    });
    const taken = await studies(late, now);
    expect(taken).toEqual(late.slice(0, todaysReviews - early.length));
    for (const name of taken) answer(name, now);
    // The other deck's cards have kept their places.
    expect(await studies(early, now + minute)).toEqual(early);
    expect(await studies(late, now + minute)).toEqual([]);
  });

  it("wait behind no card left live in a deleted deck, its memory stored or computed at this read", async () => {
    const names = Array.from({ length: todaysReviews }, (_, index) => nameOf(index));
    postgrest.seed("decks", deckRow("gone", "Greek", true));
    postgrest.seed(
      "cards",
      ...["stored", "stale"].map((name) => cardRow(name, "gone", name)),
      ...names.map((name) => cardRow(name, "deck", name)),
    );
    for (const name of ["stored", "stale"]) answer(name, now - 3 * day);
    postgrest.seed("reviews", reviewRow("later", "stale", now - 3 * day + 1000, defaultAnswerMs));
    names.forEach((name, index) => {
      answer(name, now - 2 * day + index * minute);
    });
    expect(await studies(names, now)).toEqual(names);
  });
});
