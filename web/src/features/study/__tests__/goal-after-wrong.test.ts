import { beforeAll, describe, expect, it } from "vitest";

import type { CardId, DeckId } from "@/features/decks";
import { textContent } from "@/testing/content";

import type { Answer } from "../answer-write";
import { loadEngine } from "../engine";
import { type SessionPlan, type StudyCard, StudySession } from "../session";

// The day's goal is met only once the cards missed on the way to it are known (ADR 0389), as
// app/test/study/goal_after_wrong_test.dart holds the phone to.

const start = Date.parse("2027-01-10T09:00:00Z");
const day = { start: start - 5 * 3_600_000, end: start + 19 * 3_600_000 };

const card = (name: string): StudyCard => ({
  id: name as CardId,
  deckId: "d1" as DeckId,
  front: [textContent(name)],
  back: [textContent(name)],
  createdAt: 0,
  text: { front: name, back: name },
  frontLength: name.length,
});

const names = (count: number) =>
  Array.from({ length: count }, (_, index) => `c${String(index + 1).padStart(2, "0")}`);

const stored = (name: string, answer: Answer) => ({
  cardId: name as CardId,
  answer,
  reviewedAt: start - 60_000,
  durationMs: 0,
});

/** A session over [fresh] new cards, the [missed] ones answered "모른다" before it opened. */
function open(
  goal: number,
  fresh: string[],
  {
    more = [],
    missed = [],
    elsewhere = { drawn: 0, finished: 0 },
    reviewsDue = 0,
    knowing = { count: 0, unknownAhead: [] },
    before = {},
  }: {
    more?: string[];
    missed?: string[];
    elsewhere?: SessionPlan["elsewhere"];
    reviewsDue?: number;
    knowing?: SessionPlan["knowing"];
    before?: Record<string, { lastReview: number; due: number }>;
  } = {},
) {
  let now = start;
  let id = 0;
  const today = missed.map((name) => stored(name, "dontKnow"));
  const study = new StudySession(
    {
      startedAt: now,
      cardless: false,
      version: "v1",
      day,
      queue: { cards: fresh.map(card), fresh: fresh.length, backlog: false },
      relearn: missed.map(card),
      known: [],
      history: Object.fromEntries(
        today.map(({ cardId, answer, reviewedAt }) => [cardId, [{ answer, at: reviewedAt }]]),
      ),
      earlier: null,
      more: more.map(card),
      unsent: 0,
      unsentDue: 0,
      target: { cards: goal, reviews: 0, reviewsDue, head: { reviews: 0, fresh: goal } },
      before,
      model: "fsrs7",
      goalDay: "2027-01-10",
      today: { answers: today, met: false },
      elsewhere,
      knowing,
      cards: fresh.length + more.length + missed.length + elsewhere.drawn + knowing.count,
    },
    () => now,
    () => `review${String((id += 1))}`,
  );
  /** Answers the card on screen, and returns its name and the write. */
  const answer = (given: Answer) => {
    const view = study.view();
    if (view.kind !== "studying") throw new Error(`no card to answer: ${view.kind}`);
    now += 30_000;
    const write = study.answer(given);
    return { shown: view.current.id as string, write };
  };
  return { study, answer };
}

beforeAll(loadEngine);

describe("a goal with cards missed on the way", () => {
  it("shows only the missed once twenty are drawn, and is met as the last of six is known", () => {
    // A day with reviews due, which only its goal meets.
    const { study, answer } = open(20, names(20), { more: names(30).slice(20), reviewsDue: 1 });
    const missed = names(6);
    const times = new Map<string, number>();
    const known = new Set<string>();
    // Six are missed once, and the first two of them twice more.
    const give = (name: string): Answer => {
      const time = (times.get(name) ?? 0) + 1;
      times.set(name, time);
      const misses = missed.indexOf(name) === -1 ? 0 : missed.indexOf(name) < 2 ? 3 : 1;
      return time > misses ? "know" : "dontKnow";
    };
    while (study.view().kind === "studying") {
      const view = study.view();
      if (view.kind !== "studying") break;
      const name = view.current.id as string;
      // Once the twenty are drawn, no new card comes before the goal.
      if (times.size >= 20) expect(missed).toContain(name);
      const given = give(name);
      const { write } = answer(given);
      if (given === "know") known.add(name);
      expect(study.view().finished).toBe(known.size);
      expect(write?.goal).toEqual({
        day: "2027-01-10",
        goal: 20,
        finished: known.size,
        met: known.size === 20,
      });
    }
    expect(study.view()).toMatchObject({ kind: "reached", finished: 20, cards: 30 });

    // Past the goal the next new cards come, each known one counted.
    study.goOn();
    const next = answer("know").shown;
    expect(next).toBe("c21");
    expect(study.view().finished).toBe(21);
    answer("dontKnow");
    expect(study.view().finished).toBe(21);
  });

  it("keeps to the missed cards of a session opened again", () => {
    const { study, answer } = open(3, [], {
      more: ["x"],
      missed: ["a"],
      elsewhere: { drawn: 2, finished: 2 },
    });
    expect(answer("dontKnow").shown).toBe("a");
    expect(answer("know").shown).toBe("a");
    expect(study.view()).toMatchObject({ kind: "reached", finished: 3 });
  });

  it("takes its cards as ever with no missed card of its own, another note holding them", () => {
    const { study, answer } = open(3, ["x", "y"], { elsewhere: { drawn: 3, finished: 2 } });
    expect(answer("know").shown).toBe("x");
    expect(study.view().kind).toBe("reached");
  });

  it("stops for the goal where a changed answer reaches it, once", () => {
    const { study, answer } = open(2, ["a", "b"], { more: ["x"] });
    answer("dontKnow");
    answer("know");
    study.toggle(0);
    expect(study.view()).toMatchObject({ kind: "reached", finished: 2 });
    study.goOn();
    study.toggle(0);
    study.toggle(0);
    expect(study.view().kind).not.toBe("reached");
  });
});

// Past the goal the session counts the cards known (ADR 0392).
describe("the cards known", () => {
  it("is what the page opened with, up with a card due or new known and down with one missed", () => {
    // "later" is due after the day with its latest answer "안다", "lost" with it "모른다".
    const ahead = { lastReview: start - 86_400_000, due: day.end + 86_400_000 };
    const { study, answer } = open(1, ["new1", "new2"], {
      more: ["later", "lost"],
      knowing: { count: 3, unknownAhead: ["lost" as CardId] },
      before: { later: ahead, lost: ahead },
    });
    expect(study.view().known).toBe(3);

    answer("know");
    study.goOn();
    expect(study.view().known).toBe(4);
    answer("dontKnow");
    expect(study.view().known).toBe(4);

    study.toggle(1);
    expect(study.view().known).toBe(5);
    study.toggle(1);
    expect(study.view().known).toBe(4);

    const current = () => {
      const view = study.view();
      return view.kind === "studying" ? (view.current.id as string) : null;
    };
    while (current() !== "later") answer("know");
    const before = study.view().known;
    // Known as the page opened, and missed now.
    answer("dontKnow");
    expect(study.view().known).toBe(before - 1);
  });

  it("keeps a card known today in the count until it is missed", () => {
    const { study, answer } = open(1, [], {
      missed: ["c1"],
      knowing: { count: 2, unknownAhead: [] },
    });
    answer("know");
    expect(study.view().known).toBe(3);
    study.toggle(0);
    expect(study.view().known).toBe(2);
  });
});
