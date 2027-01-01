import { http, HttpResponse } from "msw";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import type { CardId } from "@/features/decks";
import { day, memoryRow, reviewRow, seedDeck, start, uuidOf } from "@/testing/library";
import { supabaseUrl, testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";
import { createClient } from "@/supabase/server";

import { readDayProgress } from "../day-progress";
import { loadEngine } from "../engine";
import { readToday } from "../read-today";
import { readStudyTime } from "../read-study-time";
import { timeDayOf } from "../time-goal";

vi.mock("next/headers", () => import("@/testing/next-headers"));

// `start` is before the day goals are first kept from.
vi.mock("../study-goals", async (original) => ({
  ...(await original<object>()),
  firstGoalDay: "2026-01-01",
}));

beforeAll(async () => {
  await loadEngine();
}, 30_000);

// The day counted from the picked study time (ADR 0381), and everyone it is not open to.
describe("today counted from the picked study time", () => {
  let postgrest: FakePostgrest;
  const cards = Array.from({ length: 200 }, (_, index) => ({
    id: uuidOf(`fr-${String(index)}`) as CardId,
    createdAt: index,
  }));

  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    seedDeck(
      postgrest,
      "fr",
      cards.map((_, index) => `mot ${String(index)}`),
    );
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  const picks = (minutes: number, at = start - 40 * day) => {
    postgrest.rows.study_time_choices.length = 0;
    postgrest.seed("study_time_choices", {
      minutes,
      updated_at: new Date(at).toISOString(),
    });
  };
  const goalRow = (date: string, goal: number, finished: number) => ({
    day: date,
    goal,
    finished,
    met: finished >= goal,
    updated_at: new Date(start - day).toISOString(),
  });

  const progress = async () => {
    const read = await readToday();
    if (!("today" in read)) throw new Error("the read succeeds");
    return readDayProgress(read.today, cards);
  };

  it("leaves a user it is not open to as they were, whatever time they picked", async () => {
    const before = await progress();
    picks(1440);
    const after = await progress();

    expect(after).toEqual(before);
    expect(after.time).toBeNull();
    expect(after.studyMinutes).toBeNull();
    expect(postgrest.requests).not.toContain("GET study_time_choices");
  });

  it("holds the cards of the picked time, ten minutes where none was picked", async () => {
    postgrest.examModeOpen = true;
    const unpicked = await progress();
    if (!unpicked.time) throw new Error("the time counts the day");
    expect(unpicked.time.chosen).toBe(10);
    expect(unpicked.goal).toBe(timeDayOf(10, unpicked.time.basis).fresh);

    picks(30);
    const picked = await progress();
    expect(picked.time?.chosen).toBe(30);
    expect(picked.goal).toBe(timeDayOf(30, unpicked.time.basis).fresh);
    expect(picked.goal).toBeGreaterThan(unpicked.goal);
    expect(picked.head).toEqual({ reviews: 0, fresh: picked.goal });
  });

  it("keeps the picked minutes while an exam counts the day, with no time to ask about", async () => {
    postgrest.examModeOpen = true;
    picks(30);
    const read = await readToday();
    if (!("today" in read)) throw new Error("the read succeeds");
    const exam = { deckIds: [], daysLeft: 30, savedDaysLeft: 30, savedDays: [] };

    expect(readDayProgress(read.today, cards, exam)).toMatchObject({
      studyMinutes: 30,
      time: null,
    });
  });

  it("keeps the goal stored with the day's first answer over a time picked after it", async () => {
    postgrest.examModeOpen = true;
    postgrest.seed("reviews", reviewRow("r1", "fr-0", start, 3000));
    postgrest.seed("study_goals", goalRow("2026-01-15", 20, 1));
    picks(60, start);

    expect(await progress()).toMatchObject({ goal: 20, finished: 1, time: { chosen: 60 } });
  });

  it("asks for a longer time once 5 days answered half as much again as their goal", async () => {
    postgrest.examModeOpen = true;
    for (let ago = 1; ago <= 5; ago += 1) {
      const date = new Date(start - ago * day).toISOString().slice(0, 10);
      postgrest.seed("study_goals", goalRow(date, 2, 2));
      for (let index = 0; index < 3; index += 1) {
        const id = `fr-${String(ago * 3 + index)}`;
        const at = start - ago * day;
        postgrest.seed("reviews", reviewRow(`r${String(ago)}-${String(index)}`, id, at, 3000));
        postgrest.seed(
          "card_memories",
          memoryRow(id, { stability: 30, difficulty: 5, lastReview: at, due: start + 30 * day }),
        );
      }
    }
    picks(20);
    expect((await progress()).time?.ask).toEqual({ way: "up", minutes: 30 });

    // Days up to the one the time was picked on are not counted.
    picks(20, start - 3 * day);
    expect((await progress()).time?.ask).toBeNull();
  });

  it("counts the days after 2027-01-02 for a user who picked no time", async () => {
    postgrest.examModeOpen = true;
    const dates = ["2027-01-02", "2027-01-03", "2027-01-04"];
    dates.forEach((date, index) => {
      postgrest.seed("study_goals", goalRow(date, 2, 2));
      const at = Date.parse(`${date}T12:00:00Z`);
      postgrest.seed("reviews", reviewRow(`r${String(index)}`, `fr-${String(index)}`, at, 3000));
    });

    const read = await readStudyTime(
      await createClient(),
      testUser.id,
      Date.parse("2027-01-08T04:00:00Z"),
      "UTC",
    );

    // 2027-01-03 and 2027-01-04: the day itself is not counted.
    expect(read).toMatchObject({ study: { days: [{ cards: 1 }, { cards: 1 }] } });
  });

  it("reads no day where the picked time cannot be read", async () => {
    postgrest.examModeOpen = true;
    server.use(
      http.get(`${supabaseUrl}/rest/v1/study_time_choices`, () =>
        HttpResponse.json({ message: "down", user: testUser.id }, { status: 500 }),
      ),
    );

    expect(await readToday()).toHaveProperty("failure");
  });
});
