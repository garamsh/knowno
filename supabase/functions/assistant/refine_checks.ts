/**
 * What a button's change may not do to a card (ADR 0354): show its answer before the reveal, change
 * what a blank hides, or, made shorter, lose a condition, a number, a formula or what it is about.
 * One a line asks to have in plainer words may not say more than it did either (ADR 0355).
 * Each block is as `add_cards` takes it.
 */

import { type Inline, parseMarkup, plainText } from "../_shared/markup.ts";
import { isRecord } from "./answer.ts";

type Block = Record<string, unknown>;

/** What stands for a blank in what a card shows; no card's text holds it. */
const BLANK = "\0";
/** A table's blank that hides a number, which the meaning of a word beside it does not tell. */
const NUMBER_BLANK = "\x01";

const wordsIn = (value: unknown): string =>
  typeof value === "string" ? plainText(parseMarkup(value)) : "";
const listIn = (value: unknown): readonly unknown[] =>
  Array.isArray(value) ? value : [];

/** A card before the reveal, and what the reveal adds. */
type Sides = {
  /** The texts shown first: a text's front, a sentence with its blanks, a table's rows. */
  readonly shown: readonly string[];
  /** What each blank hides. */
  readonly hidden: readonly string[];
  /** The backs of its texts. */
  readonly backs: readonly string[];
};

function clozeSides(block: Block): Sides {
  // An older sentence keeps its answers apart, and is written again as one that holds them.
  if (typeof block.text !== "string" || Array.isArray(block.answers)) {
    return {
      shown: [String(block.text ?? "")],
      hidden: listIn(block.answers).map(String),
      backs: [],
    };
  }
  const hidden: string[] = [];
  const document = JSON.parse(
    JSON.stringify(parseMarkup(block.text)),
    (_name, item: Inline) => {
      if (item?.type !== "cloze") return item;
      hidden.push(plainText([{ type: "paragraph", content: item.answer }]));
      return {
        type: "text",
        text: item.hint ? `${BLANK}(${item.hint})` : BLANK,
      };
    },
  );
  const shown = plainText(document);
  return { shown: [shown], hidden, backs: [] };
}

function tableSides(block: Block): Sides {
  const rows = listIn(block.rows).map(listIn);
  const blanks = listIn(block.blanks).filter(isRecord);
  const isBlank = (row: number, column: number) =>
    blanks.some((blank) => blank.row === row && blank.column === column);
  return {
    shown: [
      listIn(block.columns).map(String).join(" | "),
      ...rows.map((cells, row) =>
        cells.map((cell, column) =>
          !isBlank(row, column)
            ? String(cell)
            : /\d/.test(String(cell))
            ? NUMBER_BLANK
            : BLANK
        )
          .join(" | ")
      ),
    ],
    hidden: blanks.map(({ row, column }) =>
      String(rows[Number(row)]?.[Number(column)] ?? "")
    ),
    backs: [],
  };
}

function sidesOf(blocks: readonly Block[]): Sides {
  const sides = blocks.map((block): Sides => {
    switch (block.type) {
      case "text":
        return {
          shown: [wordsIn(block.front)],
          hidden: [],
          backs: [wordsIn(block.back)],
        };
      case "cloze":
        return clozeSides(block);
      case "table":
        return tableSides(block);
      default:
        return { shown: [], hidden: [], backs: [] };
    }
  });
  return {
    shown: sides.flatMap(({ shown }) => shown),
    hidden: sides.flatMap(({ hidden }) => hidden),
    backs: sides.flatMap(({ backs }) => backs),
  };
}

/** The letters and digits of [text], where a word can be looked for. */
const lettersOf = (text: string): string =>
  text.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "");

/** Every text of [value], a block's type and what it asks aside. */
function textsIn(value: unknown): string[] {
  if (typeof value === "string") return [wordsIn(value)];
  if (Array.isArray(value)) return value.flatMap(textsIn);
  if (!isRecord(value)) return [];
  return Object.entries(value).flatMap(([name, item]) =>
    name === "type" || name === "ask" ? [] : textsIn(item)
  );
}

/** Which blocks a card has, and which sides of its texts hold words. */
const formOf = (blocks: readonly Block[]): string =>
  blocks.map(({ type, front, back }) =>
    type === "text" ? `text ${front !== ""} ${back !== ""}` : type
  ).join();

/** The parentheses of [shown] that explain a blank: beside it, or in its row of a table. */
function explains(shown: string): string[] {
  if (!shown.includes(BLANK)) return [];
  const beside = shown.includes(" | ")
    ? /[(（[]([^)）\]]*)/g
    : /\0[^\s\0(（[]*\s*[(（[]([^)）\]]*)|[(（[]([^(（[)）\]]*)[)）\]]\s*(?=\0)/g;
  return [...shown.matchAll(beside)].map((found) =>
    lettersOf(found[1] ?? found[2] ?? "")
  );
}

/** The words of [text] without the particle a word may end in. */
const stemsOf = (text: string): string[] =>
  text.split(/[^\p{L}\p{N}]+/u).map((word) =>
    lettersOf(word).replace(
      /(?<=[가-힣]{2})(?:으로|에서|이다|[은는이가을를의에로와과도])$/u,
      "",
    )
  ).filter((word) => word !== "");

/** Whether a front of [is] explains in new parentheses what the backs of [was] say. */
function defines(was: Sides, is: Sides): boolean {
  const front = was.shown.join("\n");
  const back = was.backs.join("\n");
  const old = lettersOf(front);
  const told = stemsOf(back).filter((word) =>
    word.length > 1 && !old.includes(word)
  );
  return is.shown.some((text) =>
    [...text.matchAll(/[(（]([^()（）]*)[)）]/g)].some((found) => {
      const words = lettersOf(found[1] ?? "");
      if (old.includes(words)) return false;
      // A front that ends in its meaning, over a longer back, is a term the back explains.
      const ends = text.trimEnd().endsWith(found[0]);
      return ends && back.length > front.length ||
        told.some((word) => words.includes(word));
    })
  );
}

/** Why what [after] shows before the reveal tells more of the answer than [before] did, or null. */
export function tellsAnswer(
  before: readonly Block[],
  after: readonly Block[],
): string | null {
  const was = sidesOf(before);
  const is = sidesOf(after);
  const old = lettersOf(was.shown.join(""));
  // One letter is found in too many words to tell anything.
  const newly = (answer: string) =>
    answer.length > 1 && !old.includes(answer) &&
    is.shown.some((text) => lettersOf(text).includes(answer));
  const answers = [...was.hidden, ...was.backs];
  if (answers.some((answer) => newly(lettersOf(answer)))) {
    return "its front now says its answer";
  }
  if (defines(was, is)) return "its front now explains what its answer says";
  if (was.hidden.length === 0) return null;
  if (formOf(before) !== formOf(after)) {
    return "a card with a blank keeps its blocks, and gets no new one";
  }
  if (
    was.hidden.map(lettersOf).join("\0") !== is.hidden.map(lettersOf).join("\0")
  ) return "what a blank hides must stay as it is";
  if (
    was.hidden.some((answer) =>
      answer.split(/[^\p{L}\p{N}]+/u).some((word) => newly(lettersOf(word)))
    ) ||
    is.shown.flatMap(explains).some((words) => !old.includes(words))
  ) return "it now explains what its blank hides, before the answer is shown";
  return null;
}

/** Words that limit what a card says, by what they say: one may take another's place in its group. */
const LIMITS: readonly RegExp[] = [
  // 만 as a particle, not of 하지만, 5만 or 그만.
  /[가-힣](?<!(?<!가)지|그)만(?=[은이을의에]|으로|[^가-힣]|$)|뿐|오직|오로지|유일|\bonly\b/iu,
  /제외|빼고|예외|이외|외에|밖[의에이]|말고|다른|나머지|\b(?:except|unless|without)\b/iu,
  /이상|적어도|최소|≥|크거나 같|\bat least\b/iu,
  /이하|최대|≤|작거나 같|\bat most\b/iu,
  /초과|넘[는을어으]|>|보다 [큰크클많높]|\bmore than\b/iu,
  /미만|<|보다 [작적낮]|\bless than\b/iu,
  /때|경우|동안|조건|\p{L}면(?!\p{L})|[가-힣] 시(?=[\s,에]|$)|\b(?:if|when|while)\b/iu,
  /않|아니|아닌|[안못] |못[하한할]|없|불가|금지|\b(?:not|never|no)\b|n't/iu,
  /최초|처음|첫|\bfirst\b/iu,
  /가장|제일|최[고대다저소]|\bmost\b/iu,
  /주로|대부분|대개|대체로|보통|일반적|거의|흔히|\b(?:mostly|usually)\b/iu,
  /모두|모든|전부|항상|언제나|늘 |반드시|꼭 |\b(?:all|always|must)\b/iu,
  /각각|각자|서로|\beach\b/iu,
  /약 ?(?=\d)|정도|쯤|가량|\babout\b/iu,
];

const NUMBER = /\d+(?:[.,]\d+)*/g;
/** A run of letters, digits and signs with a sign of calculation in it. */
const FORMULA =
  /[A-Za-z0-9α-ωΑ-Ω⁰¹²³⁴-⁹₀-₉()[\]{}.,'′ −\-+*/^=<>≤≥≠≈±×÷·√∛∑∫π∞]*[+*/^=<>≤≥≠≈±×÷√∛∑∫⁰¹²³⁴-⁹][A-Za-z0-9α-ωΑ-Ω⁰¹²³⁴-⁹₀-₉()[\]{}.,'′ −\-+*/^=<>≤≥≠≈±×÷·√∛∑∫π∞]*/gu;

/** [text] with an arrow and a minus each written one way. */
const oneSign = (text: string): string =>
  text.replace(/[-−=]>|⇒|➔/g, "→").replace(/−/g, "-");

/** What [blocks] say in parentheses, or before a colon at the head of what they show. */
const asidesOf = (blocks: readonly Block[]): string[] =>
  [
    ...textsIn(blocks).join("\n").matchAll(/[(（]([^()（）]*)[)）]/g),
    ...sidesOf(blocks).shown.join("\n").matchAll(/^([^:：\n]{1,30})[:：]\s/gm),
  ].map((found) => found[1] ?? "");

/** What [after], a shorter [before], no longer says that it must, or null. */
export function losesLimit(
  before: readonly Block[],
  after: readonly Block[],
): string | null {
  const was = oneSign(textsIn(before).join("\n"));
  const is = oneSign(textsIn(after).join("\n"));
  const limit = LIMITS.find((group) => group.test(was) && !group.test(is));
  if (limit !== undefined) {
    return `it lost a word that limits what it says: ${was.match(limit)?.[0]}`;
  }
  const numbers = new Set(is.match(NUMBER));
  const number = was.match(NUMBER)?.find((one) => !numbers.has(one));
  if (number !== undefined) return `it lost a number: ${number}`;
  const unspaced = (text: string) => text.replace(/\s/g, "");
  const formula = was.match(FORMULA)?.map((one) =>
    one.replace(/^[()[\]{}.,'′ ]+|[()[\]{}.,'′ ]+$/g, "")
  ).find((one) =>
    /[\p{L}\p{N}]/u.test(one) && !unspaced(is).includes(unspaced(one))
  );
  if (formula !== undefined) return `it lost a formula: ${formula}`;
  const letters = lettersOf(is);
  const aside = asidesOf(before).find((one) =>
    stemsOf(one).some((word) => !letters.includes(word))
  );
  if (aside !== undefined) {
    return `it lost what it is about, or a condition: ${aside.trim()}`;
  }
  return null;
}

/** The most letters a front gains by being asked as a question. */
const ENDING = 6;

const sentencesOf = (text: string): number =>
  text.split(/[.!?。](?=\s|$)|\n/u).filter((one) => lettersOf(one) !== "")
    .length;

/** Whether [text] is a term or a name rather than a sentence to put in other words. */
const isTerm = (text: string): boolean => text.trim().split(/\s+/).length <= 2;

/** What [after], [before] in plainer words, says that the card did not, or null. */
export function saysMore(
  before: readonly Block[],
  after: readonly Block[],
): string | null {
  const was = sidesOf(before);
  const is = sidesOf(after);
  if (
    formOf(before) !== formOf(after) || was.shown.length !== is.shown.length
  ) return "a card put in plainer words keeps its blocks and rows";
  const old = lettersOf(textsIn(before).join(""));
  const aside = asidesOf(after).find((one) => !old.includes(lettersOf(one)));
  if (aside !== undefined) {
    return `it now explains what the card did not: ${aside.trim()}`;
  }
  const numbers = new Set(textsIn(before).join("\n").match(NUMBER));
  const number = textsIn(after).join("\n").match(NUMBER)
    ?.find((one) => !numbers.has(one));
  if (number !== undefined) {
    return `it has a number the card did not: ${number}`;
  }
  const longer = (text: string, now: string) => {
    const [had, has] = [lettersOf(text), lettersOf(now)];
    return sentencesOf(now) > Math.max(1, sentencesOf(text)) ||
      has.length > had.length * (has.includes(had) ? 1 : 1.3) + ENDING;
  };
  if (
    was.shown.some((text, index) => {
      const now = is.shown[index] ?? "";
      return longer(text, now) ||
        isTerm(text) && !lettersOf(now).includes(lettersOf(text));
    }) || was.backs.some((text, index) => {
      const now = is.backs[index] ?? "";
      return isTerm(text)
        ? lettersOf(text) !== lettersOf(now)
        : longer(text, now);
    })
  ) return "it says more than the card did, or has another word for its term";
  return null;
}
