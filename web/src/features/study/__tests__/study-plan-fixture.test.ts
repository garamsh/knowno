import { readFileSync } from "node:fs";
import path from "node:path";

import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import type { CardId } from "@/features/decks";
import { cardRow, deckRow, reviewRow, memoryRow, uuidOf } from "@/testing/library";
import { testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";

import { loadEngine } from "../engine";
import { orderQueue } from "../queue";
import type { Random } from "../random";
import { readToday } from "../read-today";
import { dailyNewCards, dailyReviews, paceOf, type StudyDayTotal } from "../study-time";
import { tomorrowOf } from "../tomorrow";
import type { Model } from "../waiting-cards";
import { timeZoneCookie } from "../time-zone";
import { dayPlanOf, leftOf } from "../today-list";

// The day's cards on the shared fixture, supabase/fixtures/study-day/plan.json, which
// app/test/study/study_plan_fixture_test.dart and supabase/tests/study_days_fixture_test.sql read
// too, so the phone, the web and the server count the same day from the same answers.

vi.mock("next/headers", () => import("@/testing/next-headers"));

/** An answer: its card's name, its time, its milliseconds and, for the day's own, whether it was "안다". */
type FixtureAnswer = [string, string, number, boolean?];

type FixtureDay = {
  name: string;
  now: string;
  minutes: number | null;
  /**
   * Each card's name, last review and due time, oldest first, and `true` for one deleted; a new card
   * has neither time.
   */
  cards: [string, string | null, string | null, true?][];
  answers: FixtureAnswer[];
  due: number;
  newCards: number;
  newCardsLeft: number;
  reviews: number;
  /** The due cards that wait for a later day, earliest due first. */
  waiting: string[];
  extra: string[];
  backlog: boolean;
  studies: string[];
  /** The cards still on "모른다", which the session puts back itself. */
  missed: string[];
  /** The cards a session shows but for those, in order, when each random draw is 0. */
  order: string[];
  /** The cards left today, and those with the cards done. */
  left: number;
  total: number;
  /** The cards the next day is expected to take, and their minutes, after the day's answers. */
  tomorrow: { cards: number; minutes: number };
};

type FixtureHistory = {
  name: string;
  timeZone: string;
  before: string;
  /** FSRS-7 when it names none. */
  model?: Model;
  answers: FixtureAnswer[];
  days: (StudyDayTotal & { start: string })[];
  pace: { reviewMs: number; firstMs: number };
  cases: FixtureDay[];
};

/** A source whose every draw is 0. */
const firstDraw: Random = { nextInt: () => 0, nextDouble: () => 0 };

const root = path.join(import.meta.dirname, "../../../../..");
const histories = JSON.parse(
  readFileSync(path.join(root, "supabase/fixtures/study-day/plan.json"), "utf8"),
) as FixtureHistory[];

const rows = (answers: readonly FixtureAnswer[]) =>
  answers.map(([card, at, ms, passed = true]) => ({
    ...reviewRow(`${card} ${at}`, card, Date.parse(at), ms),
    rating: passed ? "good" : "again",
  }));

beforeAll(loadEngine);

describe.each(histories)(
  "$name",
  ({ timeZone, before, model = "fsrs7", answers, days, pace, cases }) => {
    let postgrest: FakePostgrest;
    beforeEach(async () => {
      vi.useFakeTimers({ toFake: ["Date"] });
      setRequestCookies([...(await signedInCookies()), { name: timeZoneCookie, value: timeZone }]);
      postgrest = new FakePostgrest();
      server.use(...postgrest.handlers);
      postgrest.seed("decks", deckRow("deck", "French"));
      postgrest.seed("reviews", ...rows(answers));
      if (model === "fsrs6") {
        postgrest.seed("schedule_models", { since: "2026-01-01T00:00:00Z", model: 6 });
      }
    });
    afterEach(() => {
      vi.useRealTimers();
    });

    it("has the pace of its study days", () => {
      expect(paceOf(days, model)).toEqual(pace);
    });

    it("is read from a server that does not count the misses, at the default ones", async () => {
      vi.setSystemTime(Date.parse(before));
      postgrest.countsMisses = false;

      const read = await readToday();
      if (!("today" in read)) throw new Error("the read succeeds");
      const uncounted = days.map((day) => ({ ...day, firstMisses: null, reviewMisses: null }));
      expect(read.today.load.pace).toEqual(paceOf(uncounted, model));
    });

    it.each(cases)("$name", async (day) => {
      vi.setSystemTime(Date.parse(day.now));
      postgrest.seed("reviews", ...rows(day.answers));
      for (const [name, lastReview, due, deleted] of day.cards) {
        postgrest.seed("cards", cardRow(name, "deck", name, 0, deleted));
        if (lastReview === null || due === null) continue;
        const answered = postgrest.rows.reviews.filter(
          (row) => row.card_id === uuidOf(name),
        ).length;
        postgrest.seed(
          "card_memories",
          memoryRow(
            name,
            {
              stability: 1,
              difficulty: 5,
              lastReview: Date.parse(lastReview),
              due: Date.parse(due),
            },
            Math.max(1, answered),
          ),
        );
      }
      if (day.minutes !== null) {
        postgrest.studySettings.set(testUser.id, {
          daily_minutes: day.minutes,
          updated_at: day.now,
        });
      }

      const read = await readToday();
      if (!("today" in read)) throw new Error("the read succeeds");
      const { load, dailyMinutes, day: studyDay, answers: own } = read.today;
      const cards = day.cards.flatMap(([name, , , deleted], index) =>
        deleted ? [] : [{ id: uuidOf(name) as CardId, name, createdAt: index }],
      );
      const plan = dayPlanOf(cards, read.today.states, studyDay, own);
      const left = leftOf(plan);

      expect(load.pace).toEqual(pace);
      expect({
        due: load.due,
        newCards: dailyNewCards(load, dailyMinutes),
        newCardsLeft: studyDay.newCardsLeft,
        reviews: dailyReviews(load, dailyMinutes),
        waiting: plan.selected.waiting.map(({ name }) => name),
        extra: cards.filter(({ id }) => studyDay.extra.has(id)).map(({ name }) => name),
        backlog: plan.selected.backlog,
        studies: plan.selected.cards.map(({ name }) => name),
        missed: plan.relearn.map(({ name }) => name),
        order: orderQueue(plan.selected, firstDraw).map(({ name }) => name),
        left,
        total: left + plan.done.size,
        tomorrow: tomorrowOf(read.today, cards.filter(({ id }) => !read.today.states[id]).length),
      }).toEqual({
        due: day.due,
        newCards: day.newCards,
        newCardsLeft: day.newCardsLeft,
        reviews: day.reviews,
        waiting: day.waiting,
        extra: day.extra,
        backlog: day.backlog,
        studies: day.studies,
        missed: day.missed,
        order: day.order,
        left: day.left,
        total: day.total,
        tomorrow: day.tomorrow,
      });
    });
  },
);
