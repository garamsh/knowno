import { describe, expect, it } from "vitest";
import { block, type Block } from "../authoring";
import {
  applyRefinement,
  describeRefinement,
  type MadeCards,
  rereadCards,
  sentCards,
  startRefinement,
  undoRefinement,
  undoReread,
  withPhoto,
} from "../made-cards";
import { type Candidate, printedOf } from "../photo-candidates";
import { cardsOf } from "../section-form";
import type { Refinement } from "../refinement";

/** A note's candidate named [id], asking [front] for [back]. */
function made(id: string, front = id, back = `${id} 답`): Candidate {
  const sides = { front: [block("text", { text: front })], back: [block("text", { text: back })] };
  return {
    id,
    reverseId: `${id} r`,
    topic: "",
    kind: "note",
    identify: false,
    pronunciation: null,
    extras: [],
    selected: null,
    ...sides,
    printed: printedOf({ kind: "note", ...sides }),
  };
}
const cards = (card: Candidate) => cardsOf(card, { kind: "note", swapped: false });
const written = (text: string): Block[] => [block("text", { front: text, back: "답" })];
const nothing: Refinement = {
  changed: new Map(),
  added: [],
  removed: new Set(),
  notDone: new Set(),
  use: null,
};
const ids = (lists: MadeCards[]) => lists.map((list) => list.cards.map(({ id }) => id));
let next = 0;
const newId = () => `new ${String((next += 1))}`;

/** [lists] with [answer] to every card, and the refinement by [ask] it was. */
function refined(
  lists: MadeCards[],
  answer: Partial<Refinement>,
  ask: "shorter" | "more" = "shorter",
) {
  const all = new Set(lists.flatMap((list) => list.cards.map(({ id }) => id)));
  const sent = sentCards(lists, all, cards);
  return (now = lists, photo?: string) =>
    applyRefinement(
      now,
      startRefinement(ask),
      { ...nothing, ...answer },
      sent,
      cards,
      photo,
      newId,
    );
}

describe("cards two photos share", () => {
  const lists: MadeCards[] = [
    { id: "one", cards: [made("a"), made("b")] },
    { id: "two", cards: [] },
  ];
  it("stand once, under the photo read first, as both photos' cards", () => {
    const merged = withPhoto(lists, "two", [{ ...made("a"), id: "a2" }, made("c")]);
    expect(ids(merged)).toEqual([["a", "b"], ["c"]]);
    expect(merged[0]?.cards.map(({ alsoOn }) => alsoOn)).toEqual([["two"], undefined]);
  });
  it("stay apart where the answer differs", () => {
    const merged = withPhoto(lists, "two", [{ ...made("a", "a", "다른 답"), id: "a2" }]);
    expect(ids(merged)).toEqual([["a", "b"], ["a2"]]);
    expect(merged[0]?.cards[0]?.alsoOn).toBeUndefined();
  });
});

describe("a photo read again", () => {
  const lists = withPhoto(
    [
      { id: "one", cards: [made("a"), made("b")] },
      { id: "two", cards: [] },
    ],
    "two",
    [{ ...made("a"), id: "a2" }, made("c")],
  );
  it("has new cards for all of its own, and leaves a card it shared to the other photo", () => {
    const one = rereadCards(lists, "one", [made("d")]);
    expect(ids(one)).toEqual([["d"], ["c", "a"]]);
    expect(one[1]?.cards.map(({ alsoOn }) => alsoOn ?? [])).toEqual([[], []]);
    const two = rereadCards(lists, "two", [made("d")]);
    expect(ids(two)).toEqual([["a", "b"], ["d"]]);
    expect(two[0]?.cards[0]?.alsoOn).toEqual([]);
  });
  it.each(["one", "two"])(
    "%s taken back stands as before, beside what was done to the other",
    (photo) => {
      const after = rereadCards(lists, photo, [made("d")]).map((list) => ({
        ...list,
        cards: list.cards.map((card) => (card.id === "c" ? { ...card, selected: false } : card)),
      }));
      const back = undoReread(after, photo, lists);
      expect(ids(back)).toEqual(ids(lists));
      expect(back[0]?.cards.map(({ alsoOn }) => alsoOn ?? [])).toEqual([["two"], []]);
      if (photo === "one") expect(back[1]?.cards[0]?.selected).toBe(false);
    },
  );
});

describe("a refinement", () => {
  const lists: MadeCards[] = [
    { id: "one", cards: [made("a"), made("b")] },
    { id: "two", cards: [made("c")] },
  ];
  it("changes a card, leaves one out and puts new ones after theirs, and is taken back whole", () => {
    const answer = {
      changed: new Map([["a", written("쉬운 a")]]),
      added: [{ from: "a", blocks: written("a 둘") }],
      removed: new Set(["b"]),
    };
    const { lists: after, refinement } = refined(lists, answer)();
    expect(after[0]?.cards.map(({ cells, selected }) => [cells?.[0]?.payload, selected])).toEqual([
      [{ front: "쉬운 a", back: "답" }, null],
      [{ front: "a 둘", back: "답" }, null],
      [undefined, false],
    ]);
    expect([refinement.changed.size, refinement.added.size, refinement.leftOut.size]).toEqual([
      1, 1, 1,
    ]);
    expect(undoRefinement(after, refinement)).toEqual(lists);
  });
  it("puts cards made of a photo at the end of its own, wherever others stand", () => {
    const answer = { added: [{ from: null, blocks: written("더") }] };
    const { lists: after, refinement } = refined(lists, answer, "more")(lists, "one");
    expect(after.map((list) => list.cards.length)).toEqual([3, 1]);
    expect(describeRefinement(refinement)).toEqual(["1장을 더 만들었어요"]);
    expect(undoRefinement(after, refinement)).toEqual(lists);
  });
  it("leaves a card the user changed meanwhile as the user made it, and says so", () => {
    const answer = {
      changed: new Map([
        ["a", written("쉬운 a")],
        ["c", written("쉬운 c")],
      ]),
    };
    const mine = made("a", "내 a");
    const edited = lists.map((list) => ({
      ...list,
      cards: list.cards.map((card) => (card.id === "a" ? mine : card)),
    }));
    const { lists: after, refinement } = refined(lists, answer)(edited);
    expect(after[0]?.cards[0]).toBe(mine);
    expect(describeRefinement(refinement)).toEqual([
      "1장을 짧게 바꿨어요",
      "그동안 직접 편집한 1장은 그대로 뒀어요",
    ]);
  });
  it("taken back keeps what the user did to other cards, and a card left out since stays out", () => {
    const { lists: after, refinement } = refined(lists, {
      changed: new Map([["a", written("쉬운 a")]]),
    })();
    const mine = made("c", "내 c");
    const since = after.map((list) => ({
      ...list,
      cards: list.cards.map((card) =>
        card.id === "c" ? mine : card.id === "a" ? { ...card, selected: false } : card,
      ),
    }));
    const back = undoRefinement(since, refinement);
    expect(back[1]?.cards).toEqual([mine]);
    expect(back[0]?.cards[0]).toEqual({ ...lists[0]?.cards[0], selected: false });
  });
});
