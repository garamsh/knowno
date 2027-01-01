import { beforeAll, describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import type { Answer } from "../answer-write";
import { stateOf } from "../card-memories";
import { dayShares, dueCountsOf, usualCards } from "../daily-goal";
import { type AheadCard, daysAhead, upcomingDays } from "../days-ahead";
import { loadEngine } from "../engine";
import { type FuzzedReviewRecord, recallAt, scheduleOf, toSeconds } from "../engine-server";
import { type CardStates, orderQueue, studyDayEnd, studyDayStart } from "../queue";
import { type Random, seededRandom } from "../random";
import { dueCards, goalOrder, studyOrder } from "../study-order";
import { type StudyDayTotal, totalOf } from "../study-time";
import { type GivenAnswer, repeatAt } from "../waiting-cards";

// The days ahead 분석 shows against the cards a session then gives, in the order it opens with and up
// to each day's reviews and new cards: made-up notes studied day after day.
// app/test/study/upcoming_test.dart holds the app to the same.

const timeZone = "Asia/Seoul";
const models = [{ model: "fsrs7" as const, since: 0n }];
const dayMs = 86_400_000;

/** The first evening studied. */
const first = Date.parse("2026-10-05T20:00:00+09:00");

type Given = { cardId: CardId; answer: Answer; reviewedAt: number; durationMs: number };

/** A made-up user's notes, answered through the session's order and the engine. */
class Study {
  now = first;
  /** The study days before the one holding now, oldest first. */
  days: StudyDayTotal[] = [];
  private readonly cards: { id: CardId; createdAt: number }[];
  private readonly random: Random;
  private readonly records = new Map<CardId, FuzzedReviewRecord[]>();
  private readonly memories = new Map<CardId, AheadCard["memory"]>();
  private readonly states: CardStates = {};
  /** The answers of the day holding now, and when the reviewed cards of them were due before it. */
  private answers: Given[] = [];
  private before: Partial<Record<CardId, { due: number }>> = {};

  constructor(cards: number, seed: number) {
    this.random = seededRandom(seed);
    this.cards = Array.from({ length: cards }, (_, n) => ({
      id: `card${String(n).padStart(3, "0")}` as CardId,
      createdAt: first - 30 * dayMs + n,
    }));
  }

  /** Goes to the evening [day] days after the first. */
  goTo(day: number): void {
    if (this.answers.length > 0)
      this.days.push(totalOf(this.answers, new Set(Object.keys(this.before) as CardId[])));
    this.answers = [];
    this.before = {};
    this.now = first + day * dayMs;
  }

  /**
   * The reviews waiting today, none answered yet, and those of its goal by the [usual] cards, and
   * the new cards it holds beside them.
   */
  reviews(usual: number | null): { due: number; goal: number; fresh: number } {
    const start = studyDayStart(this.now, timeZone);
    const due = dueCountsOf(this.states, { start, timeZone, answered: new Set(), before: {} });
    const shares = dayShares(due, usual, this.cards.length - this.memories.size);
    return { due: due.today, goal: shares.reviews, fresh: shares.fresh };
  }

  /**
   * Studies the first [most] cards of the session, whose goal still holds [head], and then those of
   * them missed until each is known; returns how many it gave.
   */
  studyFirst(most: number, head = { reviews: 0, fresh: 0 }): number {
    const day = this.day();
    const queue = studyOrder(this.cards, this.states, { answered: new Set(), end: day.end });
    const given = goalOrder(orderQueue(queue, this.random), queue.fresh, head).slice(0, most);
    let missed = given
      .map(({ id }) => id)
      .filter((id) => {
        const memory = this.memories.get(id);
        const state = this.states[id];
        if (state) this.before[id] = { due: state.due };
        const recalled = memory ? recallAt(memory, this.now) : { recall: 0.76 };
        if (!("recall" in recalled)) throw new Error(recalled.error.kind);
        return !this.answer(id, recalled.recall);
      });
    // The missed cards come first in a session opened later, but one whose next time falls past the
    // day. A card shown again in the day is remembered as often as the day expects one to be.
    for (;;) {
      this.now += 3_600_000;
      const again = missed.filter((id) => {
        const repeat = repeatAt(undefined, this.answersTo(id), day, "fsrs7");
        return repeat !== null && repeat.at <= this.now;
      });
      if (again.length === 0) break;
      missed = again.filter((id) => !this.answer(id, 0.85));
    }
    return given.length;
  }

  /** The days ahead as 분석 counts them now. */
  shown(): number[] {
    const ids = [...this.memories.keys()];
    return daysAhead({
      cards: [...this.memories].flatMap(([id, memory]) => {
        const state = this.states[id];
        return state ? [{ id, memory, due: state.due }] : [];
      }),
      left: dueCards(ids, this.states, this.answers, this.day()),
      before: this.before,
      startedToday:
        new Set(this.answers.map(({ cardId }) => cardId)).size - Object.keys(this.before).length,
      unstarted: this.cards.length - this.memories.size,
      days: this.days,
      model: "fsrs7",
      now: this.now,
      timeZone,
    });
  }

  private answersTo(id: CardId): GivenAnswer[] {
    return (this.records.get(id) ?? []).map(({ answer, at }) => ({
      answer,
      at: Number(at) * 1000,
    }));
  }

  private day(): { start: number; end: number } {
    const start = studyDayStart(this.now, timeZone);
    return { start, end: studyDayEnd(start, timeZone) };
  }

  /** Answers the card [id], known as often as [recall], and returns whether it was. */
  private answer(id: CardId, recall: number): boolean {
    const durationMs = 5000 + this.random.nextInt(6000);
    this.now += durationMs;
    const answer = this.random.nextDouble() < recall ? "know" : "dontKnow";
    const records = [
      ...(this.records.get(id) ?? []),
      { answer, at: toSeconds(this.now), fuzzFactor: this.random.nextDouble() } as const,
    ];
    const scheduled = scheduleOf(records, models);
    if ("error" in scheduled || !scheduled.schedule)
      throw new Error("the engine refused an answer");
    this.records.set(id, records);
    this.memories.set(id, scheduled.schedule.memory);
    this.states[id] = stateOf(scheduled.schedule);
    this.answers.push({ cardId: id, answer, reviewedAt: this.now, durationMs });
    return answer === "know";
  }
}

/**
 * A made-up user: the notes' cards, the cards answered on each day studied, the days then away before
 * the count is read, whether today is studied first, by forty new cards on the first day of all and by
 * its reviews on any other, and whether the reviews of the days ahead are past their goal on every
 * day, on the first ones alone, or on none.
 */
type User = {
  name: string;
  cards: number;
  days: number[];
  away: number;
  todayDone: boolean;
  behind: "always" | "at first" | "never";
};

const each = (days: number, cards: number) => Array.from({ length: days }, () => cards);

const users: User[] = [
  {
    name: "more reviews than the goal every day",
    cards: 400,
    days: [...each(5, 80), ...each(8, 15)],
    away: 20,
    todayDone: true,
    behind: "always",
  },
  {
    name: "more reviews than the goal and today not studied yet",
    cards: 400,
    days: [...each(5, 80), ...each(8, 15)],
    away: 20,
    todayDone: false,
    behind: "always",
  },
  {
    name: "more reviews than the goal until they are caught up",
    cards: 400,
    days: each(14, 30),
    away: 25,
    todayDone: true,
    behind: "at first",
  },
  {
    name: "every review fits",
    cards: 600,
    days: each(14, 40),
    away: 0,
    todayDone: true,
    behind: "never",
  },
  {
    name: "the first day of all",
    cards: 200,
    days: [],
    away: 0,
    todayDone: true,
    behind: "never",
  },
  {
    name: "every card started and today not studied yet",
    cards: 90,
    days: each(14, 40),
    away: 0,
    todayDone: false,
    behind: "never",
  },
];

beforeAll(async () => {
  await loadEngine();
}, 30_000);

describe("the days ahead against the reviews a session gives", () => {
  it.each(users)("$name", (user) => {
    const runs = 25;
    const shown = each(upcomingDays, 0);
    const held = each(upcomingDays, 0);
    for (let seed = 1; seed <= runs; seed += 1) {
      const study = new Study(user.cards, seed);
      for (const [day, cards] of user.days.entries()) {
        study.goTo(day);
        study.studyFirst(cards);
      }
      const today = user.days.length + user.away;
      study.goTo(today);
      const usual = usualCards(study.days);
      const behind: boolean[] = [];
      const studyReviews = () => {
        const { due, goal, fresh } = study.reviews(usual);
        const most = Math.min(due, goal) + fresh;
        const given = study.studyFirst(most, { reviews: goal, fresh });
        expect(given).toBe(most);
        behind.push(due > goal);
        return given;
      };
      if (user.days.length === 0) study.studyFirst(40);
      else if (user.todayDone) studyReviews();
      const days = study.shown();
      if (!user.todayDone) studyReviews();
      behind.length = 0;
      for (const [day, count] of days.entries()) {
        study.goTo(today + 1 + day);
        const cards = studyReviews();
        // With today finished, tomorrow is known to the card, but past the goal: today's goal is
        // counted again without the reviews it took from the overdue, a card or two higher.
        if (day === 0 && user.todayDone) {
          expect(Math.abs(count - cards)).toBeLessThanOrEqual(user.behind === "never" ? 0 : 2);
        }
        shown[day] = (shown[day] ?? 0) + count / runs;
        held[day] = (held[day] ?? 0) + cards / runs;
      }
      expect(behind[0]).toBe(user.behind !== "never");
      expect(behind.at(-1)).toBe(user.behind === "always");
    }
    const upTo = (days: number[], day: number) =>
      days.slice(0, day + 1).reduce((sum, count) => sum + count, 0);
    for (let day = 0; day < upcomingDays; day += 1) {
      // What a user will miss is not known, so a day may differ by a few cards and by a share of what
      // it holds. The day the reviews are caught up takes up to twice as many as the one before, so a
      // few cards move it by a day and only the cards up to each day are told.
      const [expected, actual] =
        user.behind === "at first"
          ? [upTo(held, day), upTo(shown, day)]
          : [held[day] ?? 0, shown[day] ?? 0];
      expect(
        Math.abs(actual - expected),
        `day ${String(day + 1)}: shown ${shown.join(" ")}, held ${held.join(" ")}`,
      ).toBeLessThanOrEqual(3 + 0.15 * expected);
    }
  });
});
