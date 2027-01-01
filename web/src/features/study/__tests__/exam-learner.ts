import {
  type FuzzedReviewRecord,
  recallAt,
  type Schedule,
  scheduleOf,
  toSeconds,
} from "../engine-server";
import { type ExamCards, examGoalOf, examPlanOf } from "../exam-goal";
import type { StudyDayTotal } from "../study-time";

// A made-up learner for exam mode's counts (ADR 0372): the engine schedules each card, the learner
// remembers a review with the engine's probability and misses a new card's first answer at a fixed
// rate, and a missed card is answered again the same day.

const dayMs = 86_400_000;
const start = Date.parse("2027-02-01T12:00:00Z");
/** The share of new cards missed on their first answer. */
const newMissRate = 0.24;

export type SimCard = {
  answers: FuzzedReviewRecord[];
  schedule: Schedule;
  /** The day it was last answered, and the day it falls due. */
  last: number;
  due: number;
};

export function randomOf(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let mixed = Math.imul(state ^ (state >>> 15), 1 | state);
    mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), 61 | mixed);
    return ((mixed ^ (mixed >>> 14)) >>> 0) / 4_294_967_296;
  };
}

function recall(card: SimCard, at: number): number {
  const read = recallAt(card.schedule.memory, at);
  if ("error" in read) throw new Error("the engine refused a memory");
  return read.recall;
}

/** The probability of recall of [card] at the start of [day]'s study. */
export const recallOn = (card: SimCard, day: number) => recall(card, start + day * dayMs);

/** Answers [card], or a new one for null, on [day]. */
export function answer(card: SimCard | null, day: number, random: () => number): SimCard {
  let at = start + day * dayMs;
  let known = card ? random() < recall(card, at) : random() >= newMissRate;
  const answers = card ? [...card.answers] : [];
  for (;;) {
    answers.push({ answer: known ? "know" : "dontKnow", at: toSeconds(at), fuzzFactor: random() });
    const given = scheduleOf(answers, []);
    if ("error" in given || !given.schedule) throw new Error("the engine refused the answers");
    const due = Math.floor((Number(given.schedule.due) * 1000 - start) / dayMs + 0.5);
    if (known) {
      return { answers, schedule: given.schedule, last: day, due: Math.max(due, day + 1) };
    }
    known = true;
    at += 600_000;
  }
}

const model = "fsrs7";

/** The cards of [cards] and [unstarted] more as `examGoalOf` reads them at the start of [day]. */
export function countsOn(cards: readonly SimCard[], unstarted: number, day: number): ExamCards {
  return {
    unstarted,
    started: cards.map(({ due, last }) => ({ dueIn: due - day, interval: due - last })),
  };
}

/** [day]'s totals as the app keeps them, from each of its answered cards and how it was new. */
function totalsOf(reviews: readonly number[], fresh: readonly number[]): StudyDayTotal {
  const sum = (counts: readonly number[]) => counts.reduce((total, count) => total + count, 0);
  const missed = (counts: readonly number[]) => counts.filter((count) => count > 1).length;
  return {
    reviews: sum(reviews),
    reviewMs: sum(reviews) * 10_000,
    reviewCards: reviews.length,
    reviewMisses: missed(reviews),
    firstAnswers: fresh.length,
    firstMs: fresh.length * 10_000,
    firstMisses: missed(fresh),
  };
}

/**
 * A learner who, from the day an exam [length] study days away over [total] new cards is saved,
 * studies exactly each day's goal, the reviews longest due first, on every day [rests] does not
 * take. Returns the cards of each day, the cards seen and their recall on the exam's day.
 */
export function studyToExam(
  total: number,
  length: number,
  { seed = 7, rests = () => false }: { seed?: number; rests?: (day: number) => boolean } = {},
) {
  const random = randomOf(seed);
  const cards: SimCard[] = [];
  const days: StudyDayTotal[] = [];
  const loads: number[] = [];
  const due: number[] = [];
  let unstarted = total;
  const plan = examPlanOf([], { daysLeft: length, cards: countsOn([], total, 0), model });
  for (let day = 0; day < length; day += 1) {
    const dueBy = day + (day === length - 1 ? 1 : 0);
    const waiting = cards
      .map((card, index) => ({ card, index }))
      .filter(({ card }) => card.due <= dueBy)
      .sort((a, b) => a.card.due - b.card.due);
    due.push(waiting.length);
    if (rests(day)) {
      loads.push(0);
      continue;
    }
    const goal = examGoalOf(days, {
      daysLeft: length - day,
      savedDaysLeft: length,
      savedDays: [],
      cards: countsOn(cards, unstarted, day),
      model,
    });
    const reviews = waiting.slice(0, goal.reviews).map(({ card, index }) => {
      const next = answer(card, day, random);
      cards[index] = next;
      return next.answers.length - card.answers.length;
    });
    const fresh = Array.from({ length: goal.fresh }, () => {
      const card = answer(null, day, random);
      cards.push(card);
      return card.answers.length;
    });
    unstarted -= goal.fresh;
    loads.push(reviews.length + fresh.length);
    if (reviews.length + fresh.length > 0) days.push(totalsOf(reviews, fresh));
  }
  const recalls = cards.map((card) => recallOn(card, length));
  const studied = loads.filter((_, day) => !rests(day));
  return {
    plan,
    loads,
    due,
    mean: studied.reduce((sum, load) => sum + load, 0) / studied.length,
    max: Math.max(...studied),
    seen: cards.length,
    /** The share of the cards seen whose recall on the exam's day is 90% or more. */
    recalled: recalls.filter((recall) => recall >= 0.9).length / recalls.length,
  };
}
