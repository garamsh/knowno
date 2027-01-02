import { readFileSync } from "node:fs";

import { cleanup, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import type { CardId } from "@/features/decks";
import {
  type DayProgress,
  loadEngine,
  readDayProgress,
  readToday,
  studyDayEnd,
  studyDayStart,
} from "@/features/study";
import {
  cardRow,
  day,
  deckRow,
  memoryRow,
  reviewRow,
  seedDeck,
  start,
  uuidOf,
} from "@/testing/library";
import { testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

import { Today } from "../../(shell)/_components/today";
import { Study } from "../_components/study";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

const progressFixture = JSON.parse(
  readFileSync("../supabase/fixtures/study-day/progress.json", "utf8"),
) as {
  now: string;
  cases: {
    name: string;
    cards: Record<string, { count: number; due: string }>;
    answers: { group: string; count: number; from: number; to: number; durationMs: number }[];
    goals: { daysAgo: number; goal: number; finished: number; met: boolean }[];
    progress: DayProgress;
  }[];
};

/** The first study day whose goal is kept, which each test may move: `start` is before the real one. */
const first = vi.hoisted(() => ({ day: "2026-01-01", shipped: "" }));
vi.mock("@/features/study/study-goals", async (original) => {
  const shipped = await original<{ firstGoalDay: string }>();
  first.shipped = shipped.firstGoalDay;
  return {
    ...shipped,
    get firstGoalDay() {
      return first.day;
    },
  };
});

/** What a page leaves for once its response is sent, which each test runs itself. */
const later = vi.hoisted((): (() => unknown)[] => []);
vi.mock("next/server", async (original) => ({
  ...(await original<object>()),
  connection: () => Promise.resolve(),
  after: (task: () => unknown) => later.push(task),
}));

beforeAll(async () => {
  await loadEngine();
}, 30_000);

/** Each study day's goal and what was finished of it (ADR 0331). `start` is in 15 January's. */
describe("the days' goals", () => {
  let postgrest: FakePostgrest;
  const user = userEvent.setup();
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    first.day = "2026-01-01";
    later.length = 0;
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  /** Every stored day as its goal, the cards finished and whether it is met. */
  const days = (): Record<string, unknown> =>
    Object.fromEntries<unknown>(
      postgrest.rows.study_goals.map(({ day, goal, finished, met }) => [
        String(day),
        [goal, finished, met],
      ]),
    );

  async function open(...decks: string[]) {
    cleanup();
    await render(Study, {
      searchParams: Promise.resolve({ decks: decks.map(uuidOf).join(",") }),
    });
    await screen.findByRole("progressbar");
  }

  /** Presses [key], which gives or changes an answer, and waits until the server holds it. */
  async function press(key: string) {
    const writes = () =>
      postgrest.requests.filter((request) => request === "POST card_memories").length;
    const before = writes();
    vi.setSystemTime(Date.now() + 1000);
    await user.keyboard(key);
    await waitFor(() => {
      expect(writes()).toBeGreaterThan(before);
    });
  }

  /** Ends the session by its close's key, which shows what it studied. */
  const end = () => user.keyboard("{Escape}");

  /** Seeds a card of [deck] answered at [at] and due at [due]. */
  function seedStudied(deck: string, at: number, due: number) {
    postgrest.seed("decks", deckRow(deck, deck));
    postgrest.seed("cards", cardRow(`${deck}-old`, deck, `${deck} old`, 20 * day));
    postgrest.seed(
      "reviews",
      reviewRow("0192a6f0-0000-7000-8000-000000000001", `${deck}-old`, at, 1000),
    );
    postgrest.seed(
      "card_memories",
      memoryRow(`${deck}-old`, { stability: 3, difficulty: 5, lastReview: at, due }),
    );
  }

  const hour = 3_600_000;

  /** Seeds [deck] with a card per front, each to be reviewed today, unlike a new one. */
  function seedDue(deck: string, fronts: string[]) {
    seedDeck(postgrest, deck, fronts);
    for (const [index] of fronts.entries()) {
      postgrest.seed(
        "card_memories",
        memoryRow(`${deck}-${String(index)}`, {
          stability: 3,
          difficulty: 5,
          lastReview: start - 5 * day,
          due: start - hour,
        }),
      );
    }
  }

  it("go with each answer, over every deck, before the answer itself, and a day once met stays met", async () => {
    seedDue("fr", ["chat", "chien"]);
    seedDue("es", ["gato"]);

    await open("fr");
    expect(days()).toEqual({});
    await press("{ArrowRight}");
    expect(days()).toEqual({ "2026-01-15": [3, 1, false] });
    const writes = postgrest.requests.filter((request) =>
      /save_day_goals|POST reviews/.test(request),
    );
    expect(writes.slice(-2)).toEqual(["POST rpc/save_day_goals", "POST reviews"]);
    await press("{ArrowRight}");
    expect(days()).toEqual({ "2026-01-15": [3, 2, false] });

    await open("es");
    await press("{ArrowRight}");
    expect(days()).toEqual({ "2026-01-15": [3, 3, true] });
  });

  /** Milliseconds from `start` to the end of its study day, and a minute and an hour. */
  const toEnd = studyDayEnd(studyDayStart(start, "Asia/Seoul"), "Asia/Seoul") - start;
  const minute = 60_000;

  /** Answers one of two cards at `start` and the other [late] after the day's end, 04:00. */
  async function finish(late: number) {
    seedDue("fr", ["chat", "chien"]);
    await open("fr");
    await press("{ArrowRight}");
    // `press` answers a second later.
    vi.setSystemTime(start + toEnd + late - 1000);
    await press("{ArrowRight}");
  }

  /** 홈, rendered once the session is left, shows a streak of [streak] and its grass. */
  async function homeShows(streak: number) {
    cleanup();
    await render(Today, {});
    expect(screen.getByRole("region", { name: `${String(streak)}일 연속` })).toBeVisible();
    // No grass draws nothing; each of the days in a row met grew it.
    const grass = document.querySelector("[data-grass]")?.getAttribute("data-grass") ?? "0";
    expect(grass).toBe(String(streak));
  }

  it("are finished up to 06:59 by a session open since the day before", async () => {
    await finish(3 * hour - minute);
    // The same answer finishes the 16th too.
    await waitFor(() => {
      expect(days()).toEqual({ "2026-01-15": [2, 2, true], "2026-01-16": [1, 1, true] });
    });
    await homeShows(2);
  });

  it.each([
    ["07:00", 3 * hour],
    ["the next evening", 16 * hour],
  ])("are finished no more at %s, whose answer counts in its own day", async (_, late) => {
    await finish(late);
    await waitFor(() => {
      expect(days()).toEqual({ "2026-01-15": [2, 1, false], "2026-01-16": [1, 1, true] });
    });
    await homeShows(1);
  });

  it("count an answer given too late over every deck of its own day", async () => {
    // The day the session opened in has nothing in es, and the answer's own has one card.
    seedStudied("es", start - 5 * day, start + day);
    await finish(16 * hour);
    await end();
    await waitFor(() => {
      expect(days()).toMatchObject({ "2026-01-15": [2, 1, false], "2026-01-16": [2, 1, false] });
    });
    await homeShows(0);
  });

  it("stay as finished as they were when an answer is changed after them", async () => {
    seedDue("fr", ["chat", "chien"]);
    await open("fr");
    await press("{ArrowRight}");
    await press("z");
    expect(days()).toEqual({ "2026-01-15": [2, 1, false] });
    await press("z");
    await press("{ArrowRight}");
    expect(days()).toEqual({ "2026-01-15": [2, 2, true] });
  });

  it("are stored with no answer the server did not take, and sent again with it", async () => {
    seedDeck(postgrest, "fr", ["chat"]);
    await open("fr");
    const recover = postgrest.fail("study_goals", 500);
    vi.setSystemTime(start + 1000);
    await user.keyboard("{ArrowRight}");
    await screen.findByRole("alert");
    expect([postgrest.rows.reviews, days()]).toEqual([[], {}]);

    recover();
    await user.click(screen.getByRole("button", { name: "다시 시도" }));
    await waitFor(() => {
      expect(postgrest.requests).toContain("POST card_states");
    });
    expect(postgrest.rows.reviews).toHaveLength(1);
    expect(days()).toEqual({ "2026-01-15": [1, 1, true] });
  });

  it("are neither kept nor sent before the first day they are kept", async () => {
    first.day = "2026-01-16";
    seedDeck(postgrest, "fr", ["chat"]);
    await open("fr");
    await press("{ArrowRight}");
    await render(Today, {});

    expect(postgrest.requests.filter((request) => request.includes("study_goals"))).toEqual([]);
    expect(postgrest.rows.reviews).toHaveLength(1);
  });

  it("are met once the cards left are deleted, at the goal first stored, and are not written again unchanged", async () => {
    seedDue("fr", ["chat", "chien"]);
    await open("fr");
    await press("{ArrowRight}");
    expect(days()).toEqual({ "2026-01-15": [2, 1, false] });
    const answered = postgrest.rows.reviews[0]?.card_id;
    for (const card of postgrest.rows.cards) {
      if (card.id !== answered) card.deleted_at = new Date(start).toISOString();
    }

    cleanup();
    vi.setSystemTime(Date.now() + 1000);
    await render(Today, {});
    expect(days()).toEqual({ "2026-01-15": [2, 1, true] });

    const saves = () =>
      postgrest.requests.filter((request) => request === "POST rpc/save_day_goals").length;
    const before = saves();
    cleanup();
    await render(Today, {});
    expect(saves()).toBe(before);
  });

  it("take in what a build that keeps no goal finished, once 홈 opens the same day", async () => {
    seedDue("fr", ["chat", "chien"]);
    await open("fr");
    await press("{ArrowRight}");
    expect(days()).toEqual({ "2026-01-15": [2, 1, false] });
    // The other card, on a build that keeps no goal: an answer and its memory alone.
    const known = postgrest.rows.reviews[0]?.card_id;
    const left = known === uuidOf("fr-0") ? "fr-1" : "fr-0";
    const at = start + 60_000;
    postgrest.seed("reviews", reviewRow("0192a6f0-0000-7000-8000-000000000002", left, at, 1000));
    postgrest.seed(
      "card_memories",
      memoryRow(left, { stability: 3, difficulty: 5, lastReview: at, due: at + 3 * day }),
    );
    cleanup();
    vi.setSystemTime(start + 120_000);
    await render(Today, {});
    expect(days()).toEqual({ "2026-01-15": [2, 2, true] });
    expect(screen.getByRole("heading", { name: "1일 연속" })).toBeVisible();
  });

  describe("a goal kept before its cards were deleted", () => {
    /** Two notes of one due card each, under today's goal of nine. */
    function seedShrunk() {
      seedDue("fr", ["chat"]);
      seedDue("es", ["gato"]);
      postgrest.seed("study_goals", {
        day: "2026-01-15",
        goal: 9,
        finished: 0,
        met: false,
        updated_at: new Date(start - hour).toISOString(),
      });
    }

    it("is met once no card is left in any note", async () => {
      seedShrunk();
      await open("fr", "es");
      await press("{ArrowRight}");
      await press("{ArrowRight}");

      expect(screen.getByRole("heading", { name: "오늘 목표 달성!" })).toBeVisible();
      expect(days()).toEqual({ "2026-01-15": [9, 2, true] });
    });

    it("is not met while another note has a card left", async () => {
      seedShrunk();
      await open("fr");
      await press("{ArrowRight}");

      expect(screen.getByRole("heading", { name: "이 노트의 카드를 모두 봤어요!" })).toBeVisible();
      expect(days()).toEqual({ "2026-01-15": [9, 1, false] });
    });
  });

  describe("not met on a past day", () => {
    /** Runs what the pages left for after their responses. */
    async function respond() {
      for (const task of later.splice(0)) await task();
    }

    /** The start of the study day [days] before `start`'s, 04:00 in Seoul. */
    const dayStart = (days: number) => studyDayStart(start - days * day, "Asia/Seoul");
    let ids = 0;

    /** Seeds an answer to [card], "Know" unless [rating] says otherwise. */
    function answered(card: string, at: number, rating = "good") {
      ids += 1;
      const id = `0192a6f0-0000-7000-8000-${String(ids).padStart(12, "0")}`;
      postgrest.seed("reviews", { ...reviewRow(id, card, at, 1000), rating });
    }

    /** Seeds the goal kept [days] days ago. */
    function kept(days: number, goal: number, finished: number, met = false) {
      postgrest.seed("study_goals", {
        day: new Date(start - days * day).toISOString().slice(0, 10),
        goal,
        finished,
        met,
        updated_at: new Date(dayStart(days) + hour).toISOString(),
      });
    }

    it("are met once the page is sent, where an older build finished them, and shown by the next", async () => {
      seedStudied("fr", dayStart(1) + hour, start + 9 * day);
      answered("es-old", dayStart(1) + 2 * hour);
      kept(1, 2, 1);

      await render(Today, {});
      expect(screen.getByRole("heading", { name: "0일 연속" })).toBeVisible();
      expect(days()).toEqual({ "2026-01-14": [2, 1, false] });
      await respond();
      expect(days()).toEqual({ "2026-01-14": [2, 2, true] });

      cleanup();
      await render(Today, {});
      expect(screen.getByRole("heading", { name: "1일 연속" })).toBeVisible();
      // With no day left not met, the answers are not read again.
      expect(later).toEqual([]);
    });

    it("are met from the study page too", async () => {
      seedDeck(postgrest, "es", ["gato"]);
      answered("a", dayStart(1));
      kept(1, 1, 0);
      await open("es");
      await respond();
      expect(days()).toEqual({ "2026-01-14": [1, 1, true] });
    });

    it("are counted again from their own day's answers, each card once, and stay so short of the goal", async () => {
      seedDeck(postgrest, "es", ["gato"]);
      kept(2, 3, 1);
      kept(1, 2, 0);
      // The 13th: one card twice, one known, one missed, and one a second before the day started.
      answered("a", dayStart(2));
      answered("a", dayStart(2) + hour);
      answered("b", dayStart(2) + hour);
      answered("d", dayStart(2) + hour, "again");
      answered("c", dayStart(2) - 1000);
      // The 14th: one card, and one as the day after it started.
      answered("a", dayStart(1) + hour);
      answered("b", dayStart(0));
      await render(Today, {});
      expect(later).toHaveLength(1);
      await respond();
      expect(days()).toMatchObject({ "2026-01-13": [3, 2, false], "2026-01-14": [2, 1, false] });

      // Control: one more card a second before 04:00 meets the 14th alone.
      answered("c", dayStart(0) - 1000);
      cleanup();
      await render(Today, {});
      await respond();
      expect(days()).toMatchObject({ "2026-01-13": [3, 2, false], "2026-01-14": [2, 2, true] });
    });

    it("are looked for over 14 days", async () => {
      seedDeck(postgrest, "es", ["gato"]);
      for (const days of [15, 14]) {
        kept(days, 1, 0);
        answered("a", dayStart(days) + hour);
      }
      await render(Today, {});
      await respond();
      expect(days()).toMatchObject({ "2025-12-31": [1, 0, false], "2026-01-01": [1, 1, true] });
    });

    it("never make a met day one that is not, whatever its answers come to", async () => {
      seedDeck(postgrest, "es", ["gato"]);
      // Met, with fewer answers than its goal.
      kept(2, 5, 5, true);
      answered("a", dayStart(2) + hour);
      kept(1, 3, 1);
      answered("a", dayStart(1) + hour);
      await render(Today, {});
      // Another device meets the 14th between the page's read and what follows it.
      const row = postgrest.rows.study_goals.find((row) => row.day === "2026-01-14");
      if (row) Object.assign(row, { finished: 3, met: true });
      await respond();
      expect(days()).toMatchObject({ "2026-01-13": [5, 5, true], "2026-01-14": [3, 3, true] });
    });

    it("stay so where the answers cannot be read, and are tried again by the next page", async () => {
      seedDeck(postgrest, "es", ["gato"]);
      kept(1, 1, 0);
      answered("a", dayStart(1) + hour);
      await render(Today, {});
      const recover = postgrest.fail("reviews", 500);
      const logged = vi.spyOn(console, "error").mockImplementation(() => undefined);
      await respond();
      expect(logged).toHaveBeenCalledOnce();
      logged.mockRestore();
      expect(days()).toEqual({ "2026-01-14": [1, 0, false] });

      recover();
      cleanup();
      await render(Today, {});
      await respond();
      expect(days()).toEqual({ "2026-01-14": [1, 1, true] });
    });
  });

  it("keep each past day that held no card, up to the first that held one", async () => {
    // Answered on the 10th and due on the 13th, which was missed, as the 14th was.
    seedStudied("fr", start - 5 * day, start - 2 * day);
    await open("fr");

    expect(days()).toEqual({ "2026-01-11": [0, 0, false], "2026-01-12": [0, 0, false] });
  });

  it("keep each past day a new card alone waited in, and none before the first answer", async () => {
    seedDeck(postgrest, "es", ["gato"]);
    for (const card of postgrest.rows.cards) {
      card.created_at = new Date(start - 20 * day).toISOString();
    }
    await open("es");
    expect(days()).toEqual({});

    seedStudied("fr", start - 3 * day, start + 9 * day);
    await open("es");
    expect(days()).toEqual({ "2026-01-13": [0, 0, false], "2026-01-14": [0, 0, false] });
  });

  it("keep the goal the screen showed with the day's first answer", async () => {
    seedDeck(
      postgrest,
      "fr",
      Array.from({ length: 30 }, (_, at) => `mot ${String(at)}`),
    );
    await render(Today, {});
    // With no answer yet to tell the pace, new cards alone make a goal of 19.
    expect(screen.getByRole("heading", { name: "오늘의 목표 19장" })).toBeVisible();

    await open("fr");
    await press("{ArrowRight}");

    expect(days()).toEqual({ "2026-01-15": [19, 1, true] });
  });

  it("go on from the last day kept, on any device, and only for the user", async () => {
    seedStudied("fr", start - 5 * day, start + 9 * day);
    postgrest.seed("study_goals", {
      day: "2026-01-13",
      goal: 4,
      finished: 1,
      met: false,
      updated_at: new Date(start - 2 * day).toISOString(),
    });
    await render(Today, {});

    expect(days()).toEqual({ "2026-01-13": [4, 1, false], "2026-01-14": [0, 0, false] });
    expect(new Set(postgrest.rows.study_goals.map((row) => row.user_id))).toEqual(
      new Set([testUser.id]),
    );
  });

  it("carry the streak on 홈 over the days just found to have held no card, and end it at one partly done", async () => {
    seedStudied("fr", start - 5 * day, start + 9 * day);
    await render(Today, {});
    const week = () => within(screen.getByRole("region", { name: /일 연속$/ })).getByRole("img");
    expect(screen.getByRole("heading", { name: "1일 연속" })).toBeVisible();
    expect(week()).toHaveAccessibleName(
      /^\S+, 안 함\. \S+, 채움\. (?:\S+, 볼 카드 없음\. ){4}오늘, 볼 카드 없음$/,
    );

    // Control: with the day answered in partly done, no day is met.
    postgrest.seed("study_goals", {
      day: "2026-01-10",
      goal: 4,
      finished: 1,
      met: false,
      updated_at: new Date(start - 5 * day).toISOString(),
    });
    cleanup();
    await render(Today, {});
    expect(screen.getByRole("heading", { name: "0일 연속" })).toBeVisible();
    expect(week()).toHaveAccessibleName(/^\S+, 안 함\. \S+, 4장 중 1장\. /);
  });

  it("add today to the streak once every deck's cards are done, and not before", async () => {
    seedDue("fr", ["chat"]);
    seedDue("es", ["gato"]);
    await open("fr");
    await press("{ArrowRight}");
    // The session's cards are done, and the day's are not.
    await waitFor(() => {
      expect(postgrest.rows.reviews).toHaveLength(1);
    });
    cleanup();
    await render(Today, {});
    expect(screen.getByRole("heading", { name: "0일 연속" })).toBeVisible();
    cleanup();
    await open("es");
    await press("{ArrowRight}");
    await waitFor(() => {
      expect(days()).toEqual({ "2026-01-15": [2, 2, true] });
    });
    cleanup();
    await render(Today, {});
    expect(screen.getByRole("heading", { name: "1일 연속" })).toBeVisible();
  });

  describe("today's progress", () => {
    /** The goal, the cards finished and whether the day is met, from what is stored now. */
    async function progress() {
      const { goal, finished, met } = await read();
      return [goal, finished, met];
    }

    async function read() {
      const today = await readToday();
      if ("failure" in today) throw new Error(today.failure);
      return readDayProgress(
        today.today,
        postgrest.rows.cards.map(({ id, created_at }) => ({
          id: String(id) as CardId,
          createdAt: Date.parse(String(created_at)),
        })),
      );
    }

    /** Seeds the goal of the day [ago] days before today's. */
    function stored(ago: number, goal: number, finished: number, met = finished >= goal) {
      postgrest.seed("study_goals", {
        day: new Date(start - ago * day).toISOString().slice(0, 10),
        goal,
        finished,
        met,
        updated_at: new Date(start - ago * day).toISOString(),
      });
    }

    it("counts each card answered once towards the goal stored, else towards one answering does not move", async () => {
      seedStudied("fr", start - 5 * day, start);
      seedDeck(postgrest, "es", ["gato", "perro", "pez"]);
      expect(await progress()).toEqual([4, 0, false]);

      for (const n of [2, 3]) {
        const id = `0192a6f0-0000-7000-8000-00000000000${String(n)}`;
        postgrest.seed("reviews", reviewRow(id, "fr-old", start + n * 1000, 1000));
      }
      vi.setSystemTime(start + 10_000);
      expect(await progress()).toEqual([4, 1, false]);

      stored(0, 2, 1);
      expect(await progress()).toEqual([2, 1, false]);
      postgrest.rows.study_goals = [];
      // More than the day still has.
      stored(0, 9, 1);
      expect(await progress()).toEqual([4, 1, false]);
    });

    // app/test/study/study_goals_test.dart reads the same cases.
    it.each(progressFixture.cases)("from the shared fixture: $name", async (spec) => {
      const now = Date.parse(progressFixture.now);
      first.day = "2025-01-01";
      postgrest.seed("decks", deckRow("deck", "deck"));
      const given = new Map<string, number[]>();
      let ids = 0;
      for (const { group, count, from, to, durationMs } of spec.answers) {
        for (let ago = from; ago >= to; ago -= 1) {
          for (let n = 0; n < count; n += 1) {
            const card = `${group}-${String(n)}`;
            const at = now - ago * day;
            given.set(card, [...(given.get(card) ?? []), at]);
            ids += 1;
            const id = `0192a6f0-0000-7000-8000-${String(ids).padStart(12, "0")}`;
            postgrest.seed("reviews", reviewRow(id, card, at, durationMs));
          }
        }
      }
      for (const [group, { count, due }] of Object.entries(spec.cards)) {
        for (let n = 0; n < count; n += 1) {
          const card = `${group}-${String(n)}`;
          const answers = given.get(card) ?? [];
          const state = {
            stability: 5,
            difficulty: 5,
            lastReview: answers.at(-1) ?? now,
            due: Date.parse(due),
          };
          postgrest.seed("cards", cardRow(card, "deck", card, 60 * day));
          postgrest.seed("card_memories", memoryRow(card, state, answers.length));
        }
      }
      for (const { daysAgo, goal, finished, met } of spec.goals) {
        stored(daysAgo, goal, finished, met);
      }
      vi.setSystemTime(now);
      expect(await read()).toMatchObject(spec.progress);
    });

    it("is met by one card on a day with no review due, and once the stored goal is", async () => {
      seedStudied("fr", start - 5 * day, start + 9 * day);
      seedDeck(postgrest, "es", ["gato", "perro"]);
      stored(0, 2, 1, true);
      expect(await progress()).toEqual([2, 0, true]);

      postgrest.rows.study_goals = [];
      expect(await progress()).toEqual([2, 0, false]);
      postgrest.seed(
        "reviews",
        reviewRow("0192a6f0-0000-7000-8000-000000000002", "es-0", start, 1000),
      );
      vi.setSystemTime(start + 10_000);
      expect(await progress()).toEqual([2, 1, true]);
    });

    it("raises the least of a day with new cards once each of the last seven days with a goal reached it", async () => {
      seedDeck(
        postgrest,
        "es",
        Array.from({ length: 40 }, (_, n) => `card ${String(n)}`),
      );
      let ids = 10;
      for (let ago = 8; ago > 0; ago -= 1) {
        for (let card = 0; card < 6; card += 1) {
          ids += 1;
          const id = `0192a6f0-0000-7000-8000-0000000000${String(ids)}`;
          const name = `old-${String(card)}`;
          postgrest.seed("reviews", reviewRow(id, name, start - ago * day, 1000));
        }
      }
      // The day before the seven does not count, nor do days of rest.
      stored(9, 9, 1);
      for (let ago = 8; ago > 1; ago -= 1) stored(ago, 6, 6);
      stored(1, 0, 0, false);
      const [raised] = await progress();

      postgrest.rows.study_goals = [];
      stored(2, 7, 6);
      expect(await progress()).toEqual([6, 0, false]);
      expect(raised).toBeGreaterThan(6);

      // Control: a day with no goal stored counts as reached.
      postgrest.rows.study_goals = [];
      expect((await progress())[0]).toBe(raised);
    });
  });
});

// The session a test signs in with has ended by that day, so no page can be drawn on it.
it("are kept as the web ships from the day the server keeps them from", () => {
  expect(first.shipped).toBe("2027-01-03");
});
