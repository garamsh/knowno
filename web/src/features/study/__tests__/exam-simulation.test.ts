import { beforeAll, describe, expect, it } from "vitest";

import { answer, countsOn, randomOf, type SimCard, studyToExam } from "./exam-learner";

import { loadServerEngine } from "../engine-server";
import { examPlanOf } from "../exam-goal";

// Exam mode's counts (ADR 0372) against a made-up learner the engine schedules.

beforeAll(loadServerEngine);

/** [perDay] new cards of [total] a day for [days] with every due card answered, then [rest] off. */
function studied(total: number, perDay: number, days: number, rest: number, seed: number) {
  const random = randomOf(seed);
  const cards: SimCard[] = [];
  let unstarted = total;
  for (let day = 0; day < days; day += 1) {
    cards.forEach((card, index) => {
      if (card.due <= day) cards[index] = answer(card, day, random);
    });
    for (let taken = 0; taken < perDay && unstarted > 0; taken += 1, unstarted -= 1) {
      cards.push(answer(null, day, random));
    }
  }
  return { cards, unstarted, today: days + rest, random };
}

/**
 * The cards a day it took to answer every due card of [made] and its new ones, spread evenly over
 * the [length] days but for the review-only days at the end.
 */
function takenPerDay(made: ReturnType<typeof studied>, length: number): number {
  const { cards, today, random } = made;
  const reviewOnly =
    length < 10 ? Math.min(1, length - 1) : Math.min(28, Math.max(3, Math.round(length / 5)));
  let { unstarted } = made;
  let taken = 0;
  for (let day = today; day < today + length; day += 1) {
    cards.forEach((card, index) => {
      if (card.due > day) return;
      cards[index] = answer(card, day, random);
      taken += 1;
    });
    const left = today + length - reviewOnly - day;
    const fresh = left > 0 ? Math.ceil(unstarted / left) : 0;
    for (let index = 0; index < fresh; index += 1) cards.push(answer(null, day, random));
    unstarted -= fresh;
    taken += fresh;
  }
  return taken / length;
}

describe("the cards a day seeing every card takes", () => {
  it.each([
    ["new cards alone", 200, 0, 0, 0],
    ["a half-learnt note", 400, 20, 10, 0],
    ["an overdue note", 200, 20, 10, 30],
  ])("is within 15%% of what it takes for %s", (_, total, perDay, days, rest) => {
    for (const length of [7, 14, 30, 60, 90]) {
      let estimated = 0;
      let taken = 0;
      for (const seed of [1, 2, 3]) {
        const made = studied(total, perDay, days, rest, seed * 1000 + length + total + perDay);
        const cards = countsOn(made.cards, made.unstarted, made.today);
        estimated += examPlanOf([], { daysLeft: length, cards, model: "fsrs7" }).perDayForAll;
        taken += takenPerDay(made, length);
      }
      expect(Math.abs(estimated / taken - 1), `${String(length)} days`).toBeLessThanOrEqual(0.15);
    }
  });
});

describe("a learner who studies each day's goal to the exam", () => {
  it.each([
    [388, 30],
    [656, 90],
  ])("sees every one of %i cards in %i days and recalls 95%% at 90%%", (total, length) => {
    const run = studyToExam(total, length);
    expect(run.plan.shortOfTime).toBe(false);
    expect(run.seen).toBe(total);
    expect(run.recalled).toBeGreaterThanOrEqual(0.95);
  });

  it.each([
    [3000, 30],
    [3000, 60],
    [3000, 90],
    [3000, 180],
    [656, 7],
    [3000, 90, (day: number) => day >= 30 && day < 40],
  ])("sees about the cards the plan says, of %i in %i days, in days of its size", (...spec) => {
    const [total, length, rests] = spec;
    const run = studyToExam(total, length, rests ? { rests } : {});
    expect(run.plan.shortOfTime).toBe(true);
    expect(run.mean).toBeLessThanOrEqual(1.1 * run.plan.perDay);
    expect(run.max).toBeLessThanOrEqual(1.5 * run.plan.perDay);
    expect(Math.abs(run.seen / run.plan.covers - 1)).toBeLessThanOrEqual(0.15);
  });

  it.each([656, 3000])("takes the reviews piled up by ten days off over several days", (total) => {
    const run = studyToExam(total, 90, { rests: (day) => day >= 30 && day < 40 });
    expect(run.loads[40]).toBeLessThan(run.due[40] ?? 0);
  });

  it("goes on through two days off a week", () => {
    const run = studyToExam(656, 90, { rests: (day) => day % 7 >= 5 });
    expect(run.seen).toBe(656);
    expect(run.recalled).toBeGreaterThanOrEqual(0.9);
  });
});
