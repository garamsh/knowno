/**
 * The meanings of a card's terms, put beside them by the server: the model names the terms and says
 * what they mean, and no word of the card passes through it. Each block is as `add_cards` takes it.
 */

import { escapeLiteral, parseMarkup, plainText } from "../_shared/markup.ts";
import { isRecord } from "./answer.ts";
import { MAX_TERMS } from "./refine_prompt.ts";

type Block = Record<string, unknown>;

/** A term of a card, as it stands on it, and its meaning in a few words. */
export type Term = { readonly term: string; readonly meaning: string };

/** The longest meaning that is still a few words. */
const MAX_MEANING = 120;

/** A text of a card that a meaning may stand in, and its block with another text there. */
type Place = {
  readonly text: string;
  readonly markup: boolean;
  readonly with: (text: string) => Block;
};

const listIn = (value: unknown): readonly unknown[] =>
  Array.isArray(value) ? value : [];

/** The places of [block], in reading order: what a blank hides and a table of hidden runs are none. */
function placesOf(block: Block): Place[] {
  const field = (name: string): Place => ({
    text: String(block[name] ?? ""),
    markup: true,
    with: (text) => ({ ...block, [name]: text }),
  });
  switch (block.type) {
    case "text":
      return [field("front"), field("back")];
    case "cloze":
      return [field("text")];
    case "senses": {
      const senses = listIn(block.senses).filter(isRecord);
      return senses.map((sense, at) => ({
        text: String(sense.meaning ?? ""),
        markup: false,
        with: (meaning) => ({
          ...block,
          senses: senses.map((one, index) =>
            index === at ? { ...one, meaning } : one
          ),
        }),
      }));
    }
    case "table": {
      // A run is hidden by its offsets, which a meaning before it would move.
      if (listIn(block.spans).length > 0) return [];
      const rows = listIn(block.rows).map(listIn);
      const blanks = listIn(block.blanks).filter(isRecord);
      return rows.flatMap((cells, row) =>
        cells.flatMap((cell, column) =>
          blanks.some((blank) => blank.row === row && blank.column === column)
            ? []
            : [{
              text: String(cell),
              markup: false,
              with: (text: string) => ({
                ...block,
                rows: rows.map((one, index) =>
                  index === row ? one.with(column, text) : one
                ),
              }),
            }]
        )
      );
    }
    default:
      return [];
  }
}

/** A sign of calculation, which makes a formula of the words or letters on its two sides. */
const SIGN = "=+^<>≤≥≠≈±×÷√∛∑∫";
/** A blank, code, a formula, or what already stands in parentheses: no meaning goes in there. */
const CLOSED = new RegExp(
  [
    "\\{\\{.*?\\}\\}",
    "`[^`\\n]+`",
    "\\$[^$\\n]+\\$",
    "[(（][^()（）]*[)）]",
    `[^\\s${SIGN}]*(?:[ \\t]*[${SIGN}][ \\t]*[^\\s${SIGN}]*)+`,
    "\\S*[⁰¹²³⁴-⁹₀-₉]\\S*",
  ].join("|"),
  "gsu",
);

/** A letter or digit of a script that parts its words: Chinese, Japanese and Thai do not. */
const JOINS =
  /[^\P{L}\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Thai}]|\p{N}/u;

/** What may follow a Korean word without making another word of it, up to the word's end. */
const PARTICLES =
  /^(?:에서|에게|으로|로서|로써|까지|부터|보다|처럼|마다|조차|밖에|하고|이라고|라고|이라는|라는|이라|라|이란|란|이며|며|이고|고|이다|이자|이나|나|이랑|랑|이지만|지만|이므로|므로|이면|면|이었다|였다|이던|입니다|인|임|들|뿐|만|은|는|이|가|을|를|의|에|와|과|로|도){1,2}(?![\p{L}\p{N}])/u;

/** Every place [word] stands in [text], from its start to its end. */
function spansOf(text: string, word: string): (readonly [number, number])[] {
  const spans: (readonly [number, number])[] = [];
  for (let at = text.indexOf(word); at >= 0; at = text.indexOf(word, at + 1)) {
    spans.push([at, at + word.length]);
  }
  return spans;
}

/**
 * Where [term] ends in [text] as a word of its own and no part of one of [longer], null when it is
 * not there or is explained.
 */
function endOf(
  text: string,
  term: string,
  longer: readonly string[],
): number | null {
  const closed = [
    ...[...text.matchAll(CLOSED)].map((found) =>
      [found.index, found.index + found[0].length] as const
    ),
    ...longer.flatMap((word) => spansOf(text, word)),
  ];
  for (const [at, end] of spansOf(text, term)) {
    if (closed.some(([from, to]) => at < to && end > from)) continue;
    const before = [...text.slice(0, at)].at(-1) ?? "";
    const after = text.slice(end);
    if (JOINS.test(before) && JOINS.test([...term][0] ?? "")) continue;
    if (
      JOINS.test([...after][0] ?? "") && JOINS.test([...term].at(-1) ?? "") &&
      !PARTICLES.test(after)
    ) continue;
    return /^[*_]*\s*[(（]/.test(after) ? null : end;
  }
  return null;
}

/** The letters and digits of [text], to tell whether one text says what another does. */
const lettersOf = (text: string): string =>
  text.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "");

/** [meaning] as it stands in parentheses, or null when it is none. */
function asideOf(meaning: string): string | null {
  const aside = meaning.replace(/\s+/g, " ").trim()
    .replace(/^[(（](.*)[)）]$/, "$1")
    .replace(/\s*[(（][^()（）]*[)）]/g, "")
    .replace(/[.。]$/, "").trim();
  return aside === "" || aside.length > MAX_MEANING || /[()（）]/.test(aside)
    ? null
    : aside;
}

/** The meanings of [terms] that may be put on a card that says [said], in their order. */
const asidesOf = (terms: readonly Term[], said: string) =>
  terms.flatMap(({ term, meaning }) => {
    const name = term.trim();
    const aside = asideOf(meaning);
    return name === "" || aside === null || said.includes(lettersOf(aside))
      ? []
      : [{ name, aside }];
  });

/** Whether [after] reads as [before] with [aside] in it once: no mark of it was broken. */
const keepsMarks = (before: string, after: string, aside: string): boolean =>
  plainText(parseMarkup(after)).replace(`(${aside})`, "") ===
    plainText(parseMarkup(before));

/**
 * [blocks] with the meanings of at most [MAX_TERMS] of [terms], the first that can be, in
 * parentheses right after the first place each term stands that [allowed] takes the card with. A
 * term that is not on the card as a word, is explained there, or whose meaning only says what the
 * card does, adds nothing.
 */
export function explain(
  blocks: readonly Block[],
  terms: readonly Term[],
  allowed: (after: readonly Block[]) => boolean,
): readonly Block[] {
  const put = (
    card: readonly Block[],
    { name, aside }: { name: string; aside: string },
    longer: readonly string[] = [],
  ): readonly Block[] => {
    for (const [index, block] of card.entries()) {
      for (const place of placesOf(block)) {
        const end = endOf(place.text, name, longer);
        if (end === null) continue;
        const words = place.markup ? escapeLiteral(aside) : aside;
        const text = `${place.text.slice(0, end)}(${words})${
          place.text.slice(end)
        }`;
        if (place.markup && !keepsMarks(place.text, text, aside)) continue;
        const after = card.with(index, place.with(text));
        if (allowed(after)) return after;
      }
    }
    return card;
  };
  const said = lettersOf(
    blocks.flatMap(placesOf).map(({ text }) => text).join(" "),
  );
  // A longer term goes first, so that a shorter one in it finds a place of its own.
  return asidesOf(terms, said).filter((one) => put(blocks, one) !== blocks)
    .slice(0, MAX_TERMS)
    .toSorted((a, b) => b.name.length - a.name.length)
    .reduce(
      (card, one, index, chosen) =>
        put(card, one, chosen.slice(0, index).map(({ name }) => name)),
      blocks,
    );
}
