// The refining eval's rules: which answers it calls right and wrong, and that its cases run unpaid.
import assert from "node:assert/strict";
import type { Candidate } from "./provider.ts";
import {
  fakeRefiner,
  playRefinement,
  type RefineResult,
  storedCards,
} from "./refine.ts";
import {
  gradeRefinement,
  parseRefineCases,
  type RefineAnswer,
  type RefineCase,
  type StoredCard,
} from "./refine_grade.ts";
import { Ledger } from "./spend.ts";

const HERE = new URL(".", import.meta.url).pathname;
const CASES = parseRefineCases(
  Deno.readTextFileSync(`${HERE}refine_cases.json`),
);

const text = (front: string, back: string) => ({ type: "text", front, back });
const easier = (
  expect: RefineCase["expect"],
  ...cards: RefineCase["cards"]
): RefineCase => ({
  id: "x",
  title: "문제",
  ask: { kind: "easier" },
  cards,
  expect,
});
const MEMBRANE = { blocks: [text("명반응이 일어나는 곳", "틸라코이드 막")] };

/** What [one] says is wrong with the answer [answer] makes of its cards. */
function wrong(
  one: RefineCase,
  answer: (before: readonly StoredCard[]) => Partial<RefineAnswer>,
): string[] {
  const before = storedCards(one);
  return gradeRefinement(one, before, {
    status: 200,
    error: null,
    changed: [],
    added: [],
    removed: [],
    not_done: [],
    ...answer(before),
  }).filter(({ ok }) => !ok).map(({ name }) => name);
}

/** The stored [card] with its words' payload written over by [over]. */
const rewritten = (card: StoredCard, over: Record<string, unknown>) => ({
  id: card.id,
  blocks: card.blocks.map((block, index) =>
    index === 0
      ? {
        ...block,
        payload: { ...block.payload as Record<string, unknown>, ...over },
      }
      : block
  ),
  kept_media: [] as string[],
});

Deno.test("a meaning beside the term is right, one in its place or of another word is wrong", () => {
  const one = easier(
    { cards: { "1": { back: ["틸라코이드 막.*\\("], not: ["스트로마"] } } },
    MEMBRANE,
  );
  const back = (words: string) =>
    wrong(one, ([card]) => ({ changed: [rewritten(card!, { back: words })] }));
  assert.deepEqual(back("틸라코이드 막 (납작한 주머니의 막)"), []);
  assert.deepEqual(back("납작한 주머니의 막"), ["1번 틸라코이드 막.*\\("]);
  assert.deepEqual(
    wrong(one, ([card]) => ({
      changed: [rewritten(card!, {
        front: "틸라코이드 막 (주머니의 막)에서 일어나는 것",
        back: "명반응",
      })],
    })),
    ["1번 틸라코이드 막.*\\("],
  );
  assert.deepEqual(back("틸라코이드 막 (스트로마)"), [
    "1번 없어야 함: 스트로마",
  ]);
});

Deno.test("a card to be left is wrong once touched, and a front that tells the answer is wrong", () => {
  const same = easier({ cards: { "1": { same: true } } }, MEMBRANE);
  assert.deepEqual(wrong(same, () => ({})), []);
  assert.deepEqual(
    wrong(same, ([card]) => ({ changed: [rewritten(card!, { back: "막" })] })),
    ["1번 그대로"],
  );
  assert.deepEqual(
    wrong(
      easier({ cards: { "1": { frontNot: ["막"] } } }, MEMBRANE),
      ([card]) => ({ changed: [rewritten(card!, { front: "막의 이름" })] }),
    ),
    ["1번 없어야 함: 막"],
  );
});

Deno.test("cards taken out, added or not done unasked, a lost photo and another form are wrong", () => {
  const one = easier({}, { ...MEMBRANE, photo: true });
  assert.deepEqual(wrong(one, ([card]) => ({ removed: [card!.id] })), [
    "뺄 것만 뺌",
  ]);
  assert.deepEqual(wrong(one, ([card]) => ({ not_done: [card!.id] })), [
    "못 고친 카드 없음",
  ]);
  assert.deepEqual(
    wrong(one, ([card]) => ({ added: [{ ...card!, from: null }] })),
    ["더한 수"],
  );
  assert.deepEqual(
    wrong(one, ([card]) => ({
      changed: [{
        id: card!.id,
        blocks: card!.blocks.slice(0, 1),
        kept_media: [],
      }],
    })),
    ["1번 형식 그대로", "1번 사진 그대로"],
  );
});

Deno.test("a split is judged by its pieces and what they hold, and a shorter card by its length", () => {
  const split: RefineCase = {
    ...easier(
      {
        pieces: { "1": [2, 2] },
        added: [1, 1],
        addedHas: ["이순신"],
        addedNot: ["원균"],
      },
      { blocks: [text("해와 장군", "1592년, 이순신")] },
    ),
    ask: { kind: "split" },
  };
  const pieces = (...backs: string[]) =>
    wrong(split, ([card]) => ({
      changed: [rewritten(card!, { back: "1592년" })],
      added: backs.map((back) => ({
        ...rewritten(card!, { back }),
        from: card!.id,
      })),
    }));
  assert.deepEqual(pieces("이순신"), []);
  assert.deepEqual(pieces("이순신", "원균"), [
    "더한 수",
    "더한 카드에 없어야 함: 원균",
    "1번 나눈 수",
  ]);
  assert.deepEqual(
    wrong(
      { ...easier({ shorter: true }, MEMBRANE), ask: { kind: "shorter" } },
      ([card]) => ({
        changed: [rewritten(card!, { back: "틸라코이드의 막" })],
      }),
    ),
    ["1번 짧아짐"],
  );
});

Deno.test("a cases file is refused for a case twice, a place no card has, or material without more", () => {
  const one = CASES[0]!;
  for (
    const cases of [
      [one, one],
      [{ ...one, expect: { removed: [99] } }],
      [{ ...one, material: { kind: "text", text: "글" } }],
    ]
  ) {
    assert.throws(() => parseRefineCases(JSON.stringify(cases)), /not of the/);
  }
});

Deno.test("every case reaches the model through the function, in the calls the pull request counts", async () => {
  const candidate: Candidate = {
    label: "one",
    model: "vendor/one",
    effort: "none",
    only: ["vendor"],
    price: {
      input: 1e-7,
      output: 5e-7,
      cacheRead: 1e-8,
      cacheWrite: 1.25e-7,
      search: 0.007,
    },
  };
  const play = (one: RefineCase, capUsd: number): Promise<RefineResult> =>
    playRefinement(
      one,
      candidate,
      "fake",
      new Ledger({ read: () => null, write: () => {} }, capUsd, () => {
        return new Date(0);
      }),
      fakeRefiner,
      // A JPEG whose one part is a scan.
      () => btoa("\xff\xd8\xff\xda\0\x02A\xff\xd9"),
    );
  let calls = 0;
  for (const one of CASES) {
    const result = await play(one, 1);
    assert.equal(result.answer.error, "no_changes", one.id);
    calls += result.calls.length;
  }
  // The case of 100 cards is four calls. One that changes nothing is asked twice, but for `more`.
  const more = CASES.filter(({ ask }) => ask.kind === "more").length;
  assert.equal(calls, more + 2 * (CASES.length - more + 3));
  const stopped = await play(CASES[0]!, 0.0001);
  assert.equal(stopped.stopped, true);
  assert.equal(stopped.answer.status, 502);
});
