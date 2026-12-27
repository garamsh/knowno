/**
 * Which cards of a new draft may say what an earlier draft's card already says (ADR 0301). Told in
 * its prompt to leave such cards out, a model still made some; shown the few likely ones beside the
 * card they resemble, it can tell which are. The likeness is of letters, so of any language.
 */

import type { Proposal } from "./tools.ts";

/** The share of a card's letter pairs an earlier card holds, and of its answer's, from which on it is likely. */
const CARD_FROM = 0.35;
const ANSWER_FROM = 0.65;
/** The share from which on the answer need not be there too, as when the same is asked the other way round. */
const CARD_ALONE_FROM = 0.65;
/** The most of a card's words shown to the model for it to tell the two apart. */
const SHOWN = 160;

/** Every text of a card's [value], in its order, its form's name and ids left out. */
function textsOf(value: unknown): string[] {
  if (typeof value === "string") return [value];
  if (typeof value !== "object" || value === null) return [];
  return Object.entries(value).flatMap(([key, held]) =>
    key === "type" || key === "id" ? [] : textsOf(held)
  );
}

/** The pairs of neighbouring letters and digits of [text]. */
function pairs(text: string): Set<string> {
  const letters = [...text.normalize("NFKC").toLowerCase()].filter((letter) =>
    /[\p{L}\p{N}]/u.test(letter)
  );
  return new Set(letters.slice(1).map((next, at) => `${letters[at]}${next}`));
}

const share = (one: Set<string>, other: Set<string>) =>
  one.size === 0 ? 0 : one.intersection(other).size / one.size;

const CLOZE = /\{\{c\d+::(.*?)(?:::.*?)?\}\}/g;

function wordsOf(card: Record<string, unknown>) {
  const texts = textsOf(card);
  const whole = texts.join(" / ");
  const blanks = [...whole.matchAll(CLOZE)].map(([, word]) => word);
  const text = whole.replace(CLOZE, "$1");
  return {
    text,
    pairs: pairs(text),
    answer: pairs(blanks.length > 0 ? blanks.join(" ") : texts.at(-1) ?? ""),
  };
}

/** Whether [draft] is [other] made over: at least half of its cards may say what one of [other] does. */
export function isMadeOver(draft: Proposal, other: Proposal): boolean {
  const cards = draft.groups.reduce((sum, { cards }) => sum + cards.length, 0);
  return likelyRepeats(draft, [other]).length * 2 >= cards;
}

export type Likeness = {
  /** The card's number through its draft, as `revise_cards` takes it. */
  readonly number: number;
  readonly card: string;
  readonly earlier: string;
};

/**
 * The cards of [draft] that may say what a card of [earlier] does, each beside the likest one: the
 * one that shares its rarest pairs, since cards made alike share the common ones and differ in a name.
 */
export function likelyRepeats(
  draft: Proposal,
  earlier: readonly Proposal[],
): Likeness[] {
  const wordsIn = (proposal: Proposal) =>
    proposal.groups.flatMap((group) =>
      group.cards.map(({ card }) => wordsOf(card))
    );
  const shown = earlier.filter((one) =>
    one.kind === "cards" && one.id !== draft.id
  ).flatMap(wordsIn);
  const held = new Map<string, number>();
  for (const one of shown) {
    for (const pair of one.pairs) held.set(pair, (held.get(pair) ?? 0) + 1);
  }
  const rare = (one: Set<string>, other: Set<string>) =>
    [...one.intersection(other)].reduce(
      (sum, pair) => sum + 1 / (held.get(pair) ?? 1),
      0,
    );
  const cut = (text: string) => [...text].slice(0, SHOWN).join("");
  return wordsIn(draft).flatMap((card, index) => {
    const likest = shown.map((one) => ({
      text: one.text,
      whole: share(card.pairs, one.pairs),
      answer: share(card.answer, one.pairs),
      rare: rare(card.pairs, one.pairs),
    })).filter(({ whole, answer }) =>
      whole >= CARD_ALONE_FROM || (whole >= CARD_FROM && answer >= ANSWER_FROM)
    ).sort((a, b) => b.rare - a.rare)[0];
    return likest === undefined ? [] : [{
      number: index + 1,
      card: cut(card.text),
      earlier: cut(likest.text),
    }];
  });
}
