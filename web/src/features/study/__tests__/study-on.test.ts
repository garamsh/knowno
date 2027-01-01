import { beforeAll, describe, expect, it } from "vitest";

import type { CardId, DeckId } from "@/features/decks";
import { textContent } from "@/testing/content";

import { loadEngine } from "../engine";
import { type SessionPlan, type StudyCard, StudySession } from "../session";

const start = Date.UTC(2026, 0, 15, 9);

const card = (front: string): StudyCard => ({
  id: front as CardId,
  deckId: "d1" as DeckId,
  front: [textContent(front)],
  back: [textContent(`${front} back`)],
  createdAt: start,
  text: { front, back: `${front} back` },
  frontLength: front.length,
});

/**
 * A plan over [due] due cards, then [fresh] new ones, then [early] ones, with today's goal of
 * [goal] cards and [stored] cards known before it opened.
 */
function plan({
  due = [] as string[],
  fresh = [] as string[],
  early = [] as string[],
  goal = 0,
  reviewsDue = due.length,
  stored = 0,
  backlog = false,
}: {
  due?: string[];
  fresh?: string[];
  early?: string[];
  goal?: number;
  reviewsDue?: number;
  stored?: number;
  backlog?: boolean;
}): SessionPlan {
  return {
    startedAt: start,
    cardless: false,
    version: "v1",
    day: { start: start - 43_200_000, end: start + 43_200_000 },
    queue: { cards: [...due, ...fresh].map(card), fresh: fresh.length, backlog },
    more: early.map(card),
    unsent: 0,
    unsentDue: 0,
    relearn: [],
    known: [],
    history: {},
    model: "fsrs6",
    earlier: null,
    before: {},
    target: {
      cards: goal,
      reviews: Math.min(goal, reviewsDue),
      reviewsDue,
      head: { reviews: 0, fresh: 0 },
    },
    goalDay: null,
    today: {
      answers: Array.from({ length: stored }, (_, index) => ({
        cardId: `stored${String(index)}` as CardId,
        answer: "know" as const,
        reviewedAt: start - 1000,
        durationMs: 0,
      })),
      met: false,
      streakBefore: 0,
      weekBefore: [],
      grassBefore: 0,
      date: 0,
    },
    elsewhere: 0,
  };
}

function open(of: SessionPlan): StudySession {
  let id = 0;
  return new StudySession(
    of,
    () => start,
    () => `review${String((id += 1))}`,
  );
}

/** Answers "안다" until the session stops, and returns the cards answered. */
function answerOn(study: StudySession): string[] {
  const shown: string[] = [];
  for (let view = study.view(); view.kind === "studying"; view = study.view()) {
    shown.push(view.current.id);
    study.answer("know");
  }
  return shown;
}

beforeAll(loadEngine);

describe("a session with no quota", () => {
  it("studies the due, the new and then the early cards, and stops once at today's goal", () => {
    const study = open(plan({ due: ["a"], fresh: ["b"], early: ["c", "d"], goal: 2 }));
    expect(answerOn(study)).toEqual(["a", "b"]);
    expect(study.view()).toMatchObject({ kind: "reached", studied: 2, target: 2 });
    // A stop takes no answer.
    expect(study.answer("know")).toBeNull();
    study.goOn();
    expect(answerOn(study)).toEqual(["c", "d"]);
    expect(study.view()).toMatchObject({ kind: "allSeen", studied: 4 });
  });

  it("does not stop at a goal reached before it opened", () => {
    const study = open(plan({ early: ["a", "b"], goal: 2, stored: 2 }));
    expect(answerOn(study)).toEqual(["a", "b"]);
    expect(study.view().kind).toBe("allSeen");
  });

  it("stops once as a backlog's due cards are all answered, past the goal", () => {
    const study = open(
      plan({ due: ["a", "b", "c"], fresh: ["n"], goal: 1, reviewsDue: 3, backlog: true }),
    );
    study.answer("know");
    expect(study.view().kind).toBe("reached");
    study.goOn();
    study.answer("know");
    study.answer("know");
    expect(study.view().kind).toBe("cleared");
    study.goOn();
    expect(answerOn(study)).toEqual(["n"]);
  });

  it("meets a day with no review due by its first answer, and another by its goal", () => {
    const rest = open(plan({ fresh: ["a", "b"], goal: 2, reviewsDue: 0 }));
    rest.answer("know");
    expect(rest.end()).toBe(true);
    expect(rest.view()).toMatchObject({ kind: "complete", finish: { cards: 1, met: true } });

    const busy = open(plan({ due: ["a", "b"], goal: 2 }));
    busy.answer("know");
    busy.end();
    expect(busy.view()).toMatchObject({ kind: "complete", finish: { met: false } });
  });

  it("is ended only once it holds an answer of its own", () => {
    const study = open(plan({ due: ["a"], goal: 1, stored: 1 }));
    expect(study.end()).toBe(false);
    expect(study.view().kind).toBe("studying");
  });

  it("waits for the cards not sent, and takes each once", () => {
    const study = open({
      ...plan({ due: ["a"], goal: 9, reviewsDue: 2 }),
      unsent: 1,
      unsentDue: 1,
    });
    study.answer("know");
    expect(study.view().kind).toBe("loading");
    study.add({
      due: [card("a"), card("b")],
      rest: [card("c")],
      before: {},
      unsent: 0,
      unsentDue: 0,
    });
    expect(answerOn(study)).toEqual(["b", "c"]);
    expect(study.view().kind).toBe("allSeen");
  });

  it("counts a card shown again once, and never fewer", () => {
    const study = open(plan({ due: ["a", "b"], goal: 9 }));
    study.answer("dontKnow");
    study.answer("know");
    const before = study.view().studied;
    study.answer("know");
    expect([before, study.view().studied]).toEqual([2, 2]);
  });
});
