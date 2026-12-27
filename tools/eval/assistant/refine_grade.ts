/** The refining eval's cases, and what of an answer is right (ADR 0310). */

import type { Ask } from "../../../supabase/functions/assistant/refine_prompt.ts";
import { cardText, type Check } from "./grade.ts";

/** What one card must be afterwards; every string is a pattern, whatever the case of its letters. */
export type CardExpect = {
  /** Not touched at all. */
  readonly same?: boolean;
  readonly front?: readonly string[];
  readonly back?: readonly string[];
  /** Over the whole card, as `front / back`. */
  readonly has?: readonly string[];
  readonly not?: readonly string[];
  readonly frontNot?: readonly string[];
};

type Range = readonly [number, number];

export type RefineCase = {
  readonly id: string;
  readonly title: string;
  /** Kept out of every run a change of the prompt is judged by, for the grade at the end. */
  readonly final?: boolean;
  readonly ask: Ask;
  readonly material?:
    | { readonly kind: "text"; readonly text: string }
    | { readonly kind: "photo"; readonly path: string };
  /** Cards as `add_cards` takes them; `photo` also gives one a photo. */
  readonly cards: readonly {
    readonly blocks: readonly unknown[];
    readonly photo?: boolean;
  }[];
  readonly expect: {
    /** By the card's place from 1. */
    readonly cards?: Readonly<Record<string, CardExpect>>;
    /** How many cards a card becomes. */
    readonly pieces?: Readonly<Record<string, Range>>;
    /** The places of the cards taken out, none when absent. */
    readonly removed?: readonly number[];
    readonly changed?: Range;
    readonly added?: Range;
    readonly addedHas?: readonly string[];
    readonly addedNot?: readonly string[];
    /** Every changed card has fewer characters than it had. */
    readonly shorter?: boolean;
  };
};

/** A card as the client stores it. */
export type StoredCard = {
  readonly id: string;
  readonly blocks: readonly Record<string, unknown>[];
};

/** What the function answered; without a change, its lists are empty. */
export type RefineAnswer = {
  readonly status: number;
  readonly error: string | null;
  readonly changed: readonly (StoredCard & {
    readonly kept_media: readonly string[];
  })[];
  readonly added: readonly (StoredCard & { readonly from: string | null })[];
  readonly removed: readonly string[];
  readonly not_done: readonly string[];
};

const ASKS = ["easier", "shorter", "split", "more", "text"];

/** The cases of [text]; one that is not of the form fails, naming it. */
export function parseRefineCases(text: string): RefineCase[] {
  const value: unknown = JSON.parse(text);
  if (!Array.isArray(value)) throw new Error("a cases file holds a list");
  const seen = new Set<string>();
  for (const one of value) {
    const places = [
      ...Object.keys(one?.expect?.cards ?? {}),
      ...Object.keys(one?.expect?.pieces ?? {}),
      ...one?.expect?.removed ?? [],
    ].map(Number);
    if (
      typeof one?.id !== "string" || seen.has(one.id) ||
      typeof one.title !== "string" || !ASKS.includes(one.ask?.kind) ||
      !Array.isArray(one.cards) || one.cards.length === 0 ||
      (one.ask.kind === "more") !== (one.material !== undefined) ||
      typeof one.expect !== "object" ||
      !places.every((place) => place >= 1 && place <= one.cards.length)
    ) {
      throw new Error(
        `the case ${one?.id} is not of the form, or is there twice`,
      );
    }
    seen.add(one.id);
  }
  return value;
}

/** A stored card's words as `front / back`. */
export const wordsOf = (card: StoredCard): string =>
  cardText({
    blocks: card.blocks.map((block) => ({
      type: block.type,
      ...(block.payload as Record<string, unknown>),
    })),
  });

/** One side of a card's first text block, or the whole card when it has none. */
function sideOf(card: StoredCard, side: "front" | "back"): string {
  const payload = card.blocks.find(({ type }) => type === "text")?.payload as
    | Record<string, unknown>
    | undefined;
  return payload === undefined ? wordsOf(card) : String(payload[side]);
}

const mediaOf = (card: StoredCard): string[] =>
  card.blocks.flatMap((block) => {
    const { media } = block.payload as Record<string, unknown>;
    return typeof media === "string" ? [media] : [];
  });

const holds = (text: string, pattern: string) =>
  new RegExp(pattern, "iu").test(text);

const within = (count: number, [least, most]: Range) =>
  count >= least && count <= most;

/** Judges [answer] to [one], whose cards were stored as [before]. */
export function gradeRefinement(
  one: RefineCase,
  before: readonly StoredCard[],
  answer: RefineAnswer,
): Check[] {
  const checks: Check[] = [];
  const check = (name: string, ok: boolean, detail = "") =>
    checks.push({ name, ok, detail });
  const { expect } = one;

  check(
    "답이 옴",
    answer.status === 200 || answer.error === "no_changes",
    `${answer.status} ${answer.error ?? ""}`.trim(),
  );
  check("못 고친 카드 없음", answer.not_done.length === 0);

  const place = (id: string) => before.findIndex((card) => card.id === id) + 1;
  const removed = answer.removed.map(place);
  check(
    "뺄 것만 뺌",
    JSON.stringify(removed) === JSON.stringify(expect.removed ?? []),
    `뺀 카드 ${removed.join(", ") || "없음"}`,
  );
  if (expect.changed !== undefined) {
    check(
      "바뀐 수",
      within(answer.changed.length, expect.changed),
      `${answer.changed.length}장`,
    );
  }
  const added = answer.added.map(wordsOf);
  check(
    "더한 수",
    within(added.length, expect.added ?? [0, 0]),
    `${added.length}장`,
  );
  for (const pattern of expect.addedHas ?? []) {
    check(
      `더한 카드에 ${pattern}`,
      added.some((text) => holds(text, pattern)),
    );
  }
  for (const pattern of expect.addedNot ?? []) {
    const wrong = added.find((text) => holds(text, pattern));
    check(
      `더한 카드에 없어야 함: ${pattern}`,
      wrong === undefined,
      wrong,
    );
  }

  for (const [index, card] of before.entries()) {
    const after = answer.changed.find(({ id }) => id === card.id);
    const now = after ?? card;
    const wanted = expect.cards?.[String(index + 1)] ?? {};
    const text = wordsOf(now);
    const name = (what: string) => `${index + 1}번 ${what}`;
    if (wanted.same === true) {
      check(name("그대로"), after === undefined, text);
    }
    const sides: [string, readonly string[] | undefined][] = [
      [sideOf(now, "front"), wanted.front],
      [sideOf(now, "back"), wanted.back],
      [text, wanted.has],
    ];
    for (const [words, patterns] of sides) {
      for (const pattern of patterns ?? []) {
        check(name(pattern), holds(words, pattern), words);
      }
    }
    const refused: [string, readonly string[] | undefined][] = [
      [text, wanted.not],
      [sideOf(now, "front"), wanted.frontNot],
    ];
    for (const [words, patterns] of refused) {
      for (const pattern of patterns ?? []) {
        check(name(`없어야 함: ${pattern}`), !holds(words, pattern), words);
      }
    }
    const pieces = expect.pieces?.[String(index + 1)];
    if (pieces !== undefined) {
      const count = 1 +
        answer.added.filter(({ from }) => from === card.id).length;
      check(name("나눈 수"), within(count, pieces), `${count}장`);
    }
    if (after === undefined) continue;
    if (one.ask.kind !== "split") {
      const types = (of: StoredCard) =>
        of.blocks.map(({ type }) => type).join();
      check(name("형식 그대로"), types(after) === types(card), types(after));
    }
    check(
      name("사진 그대로"),
      mediaOf(after).join() === mediaOf(card).join() &&
        after.kept_media.join() === mediaOf(card).join(),
    );
    if (expect.shorter === true) {
      check(
        name("짧아짐"),
        text.length < wordsOf(card).length,
        text,
      );
    }
  }
  return checks;
}
