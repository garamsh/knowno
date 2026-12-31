import { beforeAll, describe, expect, it } from "vitest";

import type { CardId, DeckId } from "@/features/decks";

import { loadEngine } from "../engine";
import { type SessionPlan, type StudyCard, StudySession } from "../session";
import { paceOf } from "../study-time";
import { textContent } from "@/testing/content";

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
 * A session over today's new cards [today] and the new cards past them [more], with [stored]
 * answers given today before it opened, "stored0" first, those named in [extra] past the day's
 * plan and answered "모른다".
 */
function session(
  today: string[],
  more: string[],
  stored = 0,
  earlier: SessionPlan["earlier"] = null,
  extra: string[] = [],
): StudySession {
  const plan: SessionPlan = {
    startedAt: start,
    cardless: false,
    version: "v1",
    day: { start: start - 43_200_000, end: start + 43_200_000 },
    queue: { cards: today.map(card), fresh: 0, backlog: false },
    relearn: [],
    known: [],
    history: {},
    model: "fsrs6",
    resumed: false,
    earlier,
    more: more.map(card),
    extra: extra as CardId[],
    before: {},
    pace: paceOf([], "fsrs7"),
    dailyMinutes: 20,
    goal: null,
    today: {
      answers: Array.from({ length: stored }, (_, index) => ({
        cardId: `stored${String(index)}` as CardId,
        answer: extra.includes(`stored${String(index)}`)
          ? ("dontKnow" as const)
          : ("know" as const),
        reviewedAt: start - 1000,
        durationMs: 0,
      })),
      studiedMs: 0,
      met: false,
      streakBefore: 0,
      weekBefore: [],
      grassBefore: 0,
      date: 0,
    },
    elsewhere: { cards: 0, timeSpentMs: 0, left: { cards: 0, minutes: 0 } },
    unfinished: true,
  };
  let id = 0;
  return new StudySession(
    plan,
    () => start,
    () => `review${String((id += 1))}`,
  );
}

/** The front of the card on screen. */
function current(study: StudySession): string {
  const view = study.view();
  if (view.kind !== "studying") throw new Error(`no card is on screen: ${view.kind}`);
  return view.current.id;
}

beforeAll(loadEngine);

describe("studying past today's cards", () => {
  it("ends on what it finished with new cards left past today's, and a session opened with none left today takes them, oldest first, counted apart from the day's", () => {
    const study = session(["a", "b"], ["c", "d"]);
    study.answer("know");
    study.answer("know");
    expect(study.view()).toMatchObject({ kind: "complete", done: 2, total: 2, extra: 0 });

    const again = session([], ["c", "d"], 2);
    expect(current(again)).toBe("c");
    expect(again.answer("know")?.cardId).toBe("c");
    expect(current(again)).toBe("d");
    expect(again.answer("know")?.cardId).toBe("d");
    // The day's count stays at its plan; the two past it are counted apart.
    expect(again.view()).toMatchObject({ kind: "complete", done: 2, total: 2, extra: 2 });
  });

  it("shows a card answered past today's again only as the re-show after 모른다", () => {
    const study = session([], ["b", "c"], 1);
    const shown: string[] = [];
    for (const answer of ["dontKnow", "know", "know"] as const) {
      shown.push(current(study));
      study.answer(answer);
    }
    expect(shown).toEqual(["b", "c", "b"]);
    expect(study.view().kind).toBe("complete");
  });

  it("opens straight on the new cards past today's when none is left today, its size holding no card, under the plan's earlier answer until its first", () => {
    // Control: a session with a card left today opens on it, sized.
    expect(session(["a"], ["b"]).size.cards).toBe(1);

    const earlier = { card: card("stored0"), answer: "know" as const };
    const study = session([], ["b", "c"], 1, earlier);
    expect(study.size.cards).toBe(0);
    expect(study.view()).toMatchObject({
      kind: "studying",
      earlier,
      // The day's count stays at the card answered "안다" today.
      done: 1,
      total: 1,
      extra: 0,
    });
    expect(current(study)).toBe("b");
    study.answer("know");
    expect(study.view()).toMatchObject({ kind: "studying", earlier: null, extra: 1 });
  });

  it("leaves a card answered past the day's plan before it opened out of the day's count, its 모른다 included", () => {
    const study = session([], [], 2, null, ["stored1"]);
    expect(study.view()).toMatchObject({ kind: "complete", done: 1, total: 1, extra: 1 });
    // Control: with neither past the plan, both count in the day's.
    expect(session([], [], 2).view()).toMatchObject({ done: 2, total: 2, extra: 0 });
  });

  it("with no card left to take opens on the day finished when today holds an answer, and on nothing to study otherwise", () => {
    expect(session([], [], 1).view()).toMatchObject({
      kind: "complete",
      finish: { kind: "goal", cards: 1 },
    });

    expect(session([], []).view().kind).toBe("empty");
  });
});

describe("today's list in the session", () => {
  /** A plan over [queue], in a backlog or not, with [relearn] still on 모른다 from earlier today. */
  function plan(queue: string[], relearn: string[], backlog: boolean): SessionPlan {
    return {
      startedAt: start,
      cardless: false,
      version: "v1",
      day: { start: start - 43_200_000, end: start + 43_200_000 },
      queue: { cards: queue.map(card), fresh: 0, backlog },
      relearn: relearn.map(card),
      known: [],
      history: Object.fromEntries(
        relearn.map((front) => [front, [{ answer: "dontKnow" as const, at: start - 1000 }]]),
      ),
      model: "fsrs6",
      resumed: true,
      earlier: null,
      more: [],
      extra: [],
      before: {},
      pace: paceOf([], "fsrs7"),
      dailyMinutes: 20,
      goal: null,
      today: {
        answers: relearn.map((front) => ({
          cardId: front as CardId,
          answer: "dontKnow" as const,
          reviewedAt: start - 1000,
          durationMs: 0,
        })),
        studiedMs: 0,
        met: false,
        streakBefore: 0,
        weekBefore: [],
        grassBefore: 0,
        date: 0,
      },
      elsewhere: { cards: 0, timeSpentMs: 0, left: { cards: 0, minutes: 0 } },
      unfinished: true,
    };
  }

  it("puts a card still on 모른다 after a re-show's gap, in a backlog as out of one", () => {
    for (const backlog of [true, false]) {
      let id = 0;
      const study = new StudySession(
        plan(["o0", "o1", "o2", "o3", "o4", "o5", "o6", "o7"], ["x"], backlog),
        () => start,
        () => `review${String((id += 1))}`,
      );
      const shown: string[] = [];
      while (study.view().kind === "studying") {
        shown.push(current(study));
        study.answer("know");
      }
      const at = shown.indexOf("x");
      expect(at, `backlog ${String(backlog)}`).toBeGreaterThanOrEqual(3);
      expect(at, `backlog ${String(backlog)}`).toBeLessThanOrEqual(5);
    }
  });

  it("shows the due cards, then the new ones, a missed card before them once its gap has passed", () => {
    let id = 0;
    const today = plan(["d1", "d2", "n1", "n2", "n3", "n4", "n5", "n6"], [], false);
    const study = new StudySession(
      { ...today, queue: { ...today.queue, fresh: 6 } },
      () => start,
      () => `review${String((id += 1))}`,
    );
    const shown: string[] = [];
    while (study.view().kind === "studying") {
      shown.push(current(study));
      study.answer(shown.length === 2 ? "dontKnow" : "know");
    }
    expect(shown.slice(0, 2).sort()).toEqual(["d1", "d2"]);
    const missed = shown[1];
    const gap = shown.lastIndexOf(String(missed)) - 2;
    expect(gap).toBeGreaterThanOrEqual(3);
    expect(gap).toBeLessThanOrEqual(5);
    // Without it, the new cards keep their order.
    expect(shown.slice(2).filter((name) => name !== missed)).toEqual([
      "n1",
      "n2",
      "n3",
      "n4",
      "n5",
      "n6",
    ]);
  });

  it("counts the session's own answers in the day it opened in, after 04:00 too", () => {
    let now = start;
    let id = 0;
    const study = new StudySession(
      plan(["a", "b"], [], false),
      () => now,
      () => `review${String((id += 1))}`,
    );
    study.answer("know");
    expect(study.view()).toMatchObject({ done: 1, total: 2 });
    // Past the day's end, as a session left open across 04:00.
    now = start + 43_200_000 + 60_000;
    study.answer("know");
    expect(study.view()).toMatchObject({ done: 2, total: 2 });
  });

  it("counts an answer in the day with the clock set back before it", () => {
    let now = start;
    const study = new StudySession(
      plan(["a"], [], false),
      () => now,
      () => "review1",
    );
    now = start - 86_400_000;
    study.answer("know");
    expect(study.view()).toMatchObject({ kind: "complete", done: 1 });
  });

  it("past today's cards, does not bring back a card missed and then known, and leaves the day's minutes to a card known today", () => {
    let now = start;
    let id = 0;
    const today = plan([], ["today"], false);
    // Opened again after today's one card was missed, then known, which holds it for nearly an hour.
    const known = { answer: "know" as const, at: start - 1 };
    const study = new StudySession(
      {
        ...today,
        model: "fsrs7",
        dailyMinutes: 5,
        relearn: [],
        known: today.relearn,
        history: { ["today" as CardId]: [{ answer: "dontKnow", at: start - 5 * 60_000 }, known] },
        more: Array.from({ length: 20 }, (_, index) => card(`more${String(index)}`)),
        today: {
          ...today.today,
          met: true,
          answers: (["dontKnow", "know"] as const).map((answer) => ({
            cardId: "today" as CardId,
            answer,
            reviewedAt: start - 1,
            durationMs: 0,
          })),
        },
        unfinished: false,
      },
      () => now,
      () => `review${String((id += 1))}`,
    );
    const missed = current(study);
    study.answer("dontKnow");
    const shown: string[] = [];
    // More than the day's minutes, past the day's cards.
    for (let index = 0; index < 12; index += 1) {
      shown.push(current(study));
      now += 30_000;
      study.answer("know");
    }
    expect(shown.filter((name) => name === missed)).toHaveLength(1);
    expect(shown).not.toContain("today");

    now += 3_600_000;
    study.answer("know");
    expect(current(study)).toBe("today");
  });

  it("tells the finish how far the day was done when the session opened, where it then met it", () => {
    const own = plan(["a"], [], false);
    const metFrom = (changes: Partial<SessionPlan>) => {
      const study = new StudySession(
        { ...own, ...changes },
        () => start,
        () => "review1",
      );
      study.answer("know");
      const view = study.view();
      if (view.kind !== "complete") throw new Error(`the session goes on: ${view.kind}`);
      return view.finish.metFrom;
    };
    const day = "2027-01-05";
    expect(metFrom({ goal: { day, done: 1, total: 4 } }), "with two left elsewhere").toBeNull();
    expect(metFrom({ goal: { day, done: 3, total: 4 } })).toBe(0.75);
    // A day whose goal is not kept is met by its first answer.
    expect(metFrom({ goal: null })).toBe(0);
    expect(
      metFrom({ goal: { day, done: 3, total: 4 }, today: { ...own.today, met: true } }),
      "met before it opened",
    ).toBeNull();
  });
});
