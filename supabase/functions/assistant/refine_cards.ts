/**
 * The cards of a refinement (ADR 0310): read from the client as stored, shown to the model without
 * their photos and sounds, and put together again from its answer with each of those as it was.
 */

import { type IdSource, uuidV7 } from "../_shared/cards.ts";
import {
  blocksOut,
  type Cell,
  frameKey,
  parseCells,
  shownFirst,
} from "../_shared/frame.ts";
import { keptOf, MAX_BLOCKS, readCard } from "../_shared/input.ts";
import { hasBreakTag } from "../_shared/markup.ts";
import { isRecord, UUID } from "./answer.ts";
import { losesLimit, saysMore, tellsAnswer } from "./refine_checks.ts";
import { explain, type Term } from "./refine_terms.ts";
import {
  type Ask,
  type CardView,
  EVERYDAY,
  LEFT,
  type Left,
  MAX_ADDED,
  piecesOf,
  PLAINER,
  UNSURE,
} from "./refine_prompt.ts";

type Block = Record<string, unknown>;

/** A card of the request, by its number from 1. */
export type Source = {
  readonly number: number;
  readonly id: string;
  /** Its blocks as sent. */
  readonly blocks: readonly Block[];
  /** Which of them the model neither sees nor changes: a photo, a sound, or a later version's. */
  readonly held: readonly boolean[];
  /** Whether its words may change: it has some, and no block this build does not know. */
  readonly open: boolean;
  /** Its blocks as `add_cards` takes them, the held ones too. */
  readonly shown: readonly Block[];
  readonly key: string;
  readonly front: string;
};

/** The media a held block names. */
function mediaOf(block: Block): string[] {
  return isRecord(block.payload) && typeof block.payload.media === "string"
    ? [block.payload.media]
    : [];
}

function isHeld(cell: Cell): boolean {
  switch (cell.kind) {
    case "text":
    case "word":
      return false;
    case "blank":
      return cell.block.kind !== "cloze" && cell.block.kind !== "table";
    case "placed":
    case "unknown":
      return true;
  }
}

/** The request's cards, or null when one is not a stored card or two share an id. */
export function readSources(value: unknown): Source[] | null {
  if (!Array.isArray(value) || value.length === 0) return null;
  const ids = new Set<string>();
  const sources: Source[] = [];
  for (const [index, card] of value.entries()) {
    if (!isRecord(card) || typeof card.id !== "string") return null;
    const id = card.id.toLowerCase();
    const { blocks } = card;
    if (
      !UUID.test(id) || ids.has(id) || !Array.isArray(blocks) ||
      blocks.length === 0 || blocks.length > MAX_BLOCKS
    ) return null;
    const cells = parseCells(blocks);
    if (cells === null) return null;
    ids.add(id);
    const held = cells.map(isHeld);
    sources.push({
      number: index + 1,
      id,
      blocks: blocks.filter(isRecord),
      held,
      open: held.includes(false) &&
        !cells.some((cell) =>
          cell.kind === "unknown" ||
          ("block" in cell && cell.block.kind === "unsupported")
        ),
      shown: blocksOut(cells),
      key: frameKey(cells),
      front: shownFirst(cells),
    });
  }
  return sources;
}

/** The characters of every text in [value], a block's type and what it asks aside. */
function textIn(value: unknown): number {
  if (typeof value === "string") return value.length;
  if (Array.isArray(value)) {
    return value.reduce((sum: number, item) => sum + textIn(item), 0);
  }
  if (!isRecord(value)) return 0;
  return Object.entries(value).reduce(
    (sum, [name, item]) =>
      name === "type" || name === "ask" ? sum : sum + textIn(item),
    0,
  );
}

/** The blocks of [source] the model reads. */
const words = (source: Source) =>
  source.shown.filter((_, index) => !source.held[index]);

/** The characters of a card's words, which the limits count. */
export const cardText = (source: Source) => textIn(words(source));

/** [source] as the model reads it. */
export function viewOf(source: Source): CardView {
  const holds = source.shown.flatMap((block, index) =>
    source.held[index]
      ? [
        block.type === "image"
          ? "photo"
          : block.type === "audio"
          ? "sound"
          : "other",
      ]
      : []
  );
  return {
    number: source.number,
    blocks: words(source),
    ...(holds.length === 0 ? {} : { holds }),
  };
}

/** [sources] in calls of at most [cards] cards and [text] characters, a longer card in its own. */
export function batchesOf(
  sources: readonly Source[],
  cards: number,
  text: number,
): Source[][] {
  const batches: Source[][] = [];
  let left = 0;
  for (const source of sources) {
    const length = cardText(source);
    const last = batches.at(-1);
    if (last === undefined || last.length >= cards || length > left) {
      batches.push([source]);
      left = text - length;
    } else {
      last.push(source);
      left -= length;
    }
  }
  return batches;
}

type Made = { readonly blocks: readonly Block[]; readonly key: string };

/** [words] in the places the words of [source] have, around what it holds; the rest at the end. */
function around(source: Source, words: readonly unknown[]): {
  blocks: unknown[];
  held: Map<number, Block>;
} {
  const blocks: unknown[] = [];
  const held = new Map<number, Block>();
  let used = 0;
  for (const [index, block] of source.blocks.entries()) {
    if (source.held[index]) {
      held.set(blocks.length, block);
      blocks.push(source.shown[index]);
    } else if (used < words.length) blocks.push(words[used++]);
  }
  return { blocks: [...blocks, ...words.slice(used)], held };
}

/**
 * A card of words the model wrote, over [source] when it takes its place, or why it is refused.
 * [tagged] says that the card it is made from holds a `<br>` of its own.
 */
function madeOf(
  value: unknown,
  source: Source | null,
  ids: IdSource,
  tagged = false,
): Made | string {
  // A model often writes a card of one block as the block alone, which says the same.
  const blocks = isRecord(value) && typeof value.type === "string"
    ? [value]
    : isRecord(value)
    ? value.blocks
    : null;
  if (!Array.isArray(blocks)) return 'a card is {"blocks":[...]}';
  if (
    blocks.some((block) =>
      isRecord(block) && (block.type === "image" || block.type === "audio")
    )
  ) return "write no photo or sound: those the card holds stay by themselves";
  const placed = source === null
    ? { blocks, held: new Map<number, Block>() }
    : around(source, blocks);
  const read = readCard(
    { blocks: placed.blocks },
    ids,
    source === null ? { ids: new Map(), media: new Map(), tagged } : keptOf({
      front: source.blocks,
      back: [],
      template: "free",
      template_version: 2,
    }),
  );
  if (typeof read === "string") return read;
  return {
    // What the card holds goes back as it was sent, not as it was read.
    blocks: read.blocks.map((block, index) => placed.held.get(index) ?? block),
    key: read.key,
  };
}

const HAN_OR_KANA = /[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]/u;

/** Whether [blocks] hold Chinese or Japanese letters, which a model slips into Korean, and [source] none. */
const strays = (source: Source, blocks: readonly Block[]): boolean =>
  HAN_OR_KANA.test(JSON.stringify(blocks)) &&
  !HAN_OR_KANA.test(JSON.stringify(source.blocks));

/** The cards in [value]: a card of several questions, each with its answer, is as many. */
function apart(value: unknown): unknown[] {
  const blocks = isRecord(value) && Array.isArray(value.blocks)
    ? value.blocks
    : [];
  return blocks.length > 1 &&
      blocks.every((block) =>
        isRecord(block) && block.type === "text" &&
        typeof block.front === "string" && typeof block.back === "string"
      )
    ? blocks
    : [value];
}

/** What a refinement answers the client. */
export type Refined = {
  readonly changed: readonly {
    readonly id: string;
    readonly blocks: readonly Block[];
    readonly kept_media: readonly string[];
  }[];
  readonly added: readonly {
    readonly id: string;
    readonly from: string | null;
    readonly blocks: readonly Block[];
  }[];
  readonly removed: readonly string[];
  readonly not_done: readonly string[];
};

/** What is wrong with a call's arguments: a sentence for each fault, and the cards at fault. */
export type Faults = {
  readonly reasons: readonly string[];
  readonly numbers: readonly number[];
};

/**
 * One request's changes, gathered from its calls. A card is changed whole or not at all, a split's
 * every piece with it, and never twice.
 */
export class Revision {
  /** Each front in use, by its key, with the number of the card it is of; 0 for an added one. */
  readonly #fronts = new Map<string, number>();
  readonly #changed = new Map<number, readonly Made[]>();
  readonly #removed = new Set<number>();
  readonly #added: Made[] = [];
  readonly #failed = new Set<number>();
  /** The cards a line asks to have in plainer words: a second answer does not take it back. */
  readonly #plainer = new Set<number>();
  /** The cards an answer spoke of, right or wrong. */
  readonly #said = new Set<number>();
  /** Why each card the model left stays as it is, as it last said. */
  readonly #left = new Map<number, Left>();

  constructor(
    readonly sources: readonly Source[],
    readonly kind: Ask["kind"],
    readonly ids: IdSource,
  ) {
    for (const { key, number } of sources) {
      if (!this.#fronts.has(key)) this.#fronts.set(key, number);
    }
  }

  /** Whether a card was changed, added or taken out. */
  get any(): boolean {
    return this.#changed.size + this.#removed.size + this.#added.length > 0;
  }

  /** The cards of [batch] that no answer spoke of: neither changed, taken out nor left for a reason. */
  unsaid(batch: readonly Source[]): number[] {
    return this.kind === "more"
      ? []
      : batch.flatMap(({ number }) => this.#said.has(number) ? [] : [number]);
  }

  /** How many cards stay as they are, by the reason the model gave. */
  get left(): Partial<Record<Left, number>> {
    const counts: Partial<Record<Left, number>> = {};
    for (const [number, reason] of this.#left) {
      if (this.#changed.has(number) || this.#removed.has(number)) continue;
      counts[reason] = (counts[reason] ?? 0) + 1;
    }
    return counts;
  }

  /**
   * Whether the answer is no answer about [batch]: the user's own line changed and took out none of
   * its cards, or a button said nothing of any. A button may well find every card as it should be.
   */
  untouched(batch: readonly Source[]): boolean {
    return this.kind === "text"
      ? !batch.some(({ number }) =>
        this.#changed.has(number) || this.#removed.has(number)
      )
      : this.kind !== "more" && this.unsaid(batch).length === batch.length;
  }

  /** Marks the cards of [numbers] as ones that could not be done, but those that were. */
  fail(numbers: readonly number[]): void {
    for (const number of numbers) {
      if (!this.#changed.has(number) && !this.#removed.has(number)) {
        this.#failed.add(number);
      }
    }
  }

  /** Takes what is right of a call's [args] about the cards of [batch], and answers what is not. */
  take(args: unknown, batch: readonly Source[]): Faults {
    const everything = batch.map(({ number }) => number);
    if (!isRecord(args)) {
      return {
        reasons: ["the arguments were no JSON object"],
        numbers: everything,
      };
    }
    if (this.kind === "more") return this.#takeAdded(args.add);
    const { cards, remove = [] } = args;
    if (!Array.isArray(cards) || !Array.isArray(remove)) {
      return {
        reasons: ["cards and remove must be lists"],
        numbers: everything,
      };
    }
    if (this.kind === "easier") return this.#takeTerms(cards, batch);
    const reasons: string[] = [];
    const numbers: number[] = [];
    const wrong = (number: number, reason: string) => {
      reasons.push(`card ${number}: ${reason}`);
      numbers.push(number);
    };
    const find = (number: unknown) => {
      const source = batch.find((one) => one.number === number);
      if (source === undefined) {
        reasons.push("each number must be one of the cards sent");
      }
      return source;
    };
    if (this.kind === "text" && args.asks === PLAINER) {
      for (const number of everything) this.#plainer.add(number);
    }
    for (const entry of cards) {
      const source = find(isRecord(entry) ? entry.number : null);
      if (source === undefined) continue;
      this.#said.add(source.number);
      const reason = isRecord(entry) && !("becomes" in entry)
        ? LEFT.find((one) => one === entry.leave)
        : undefined;
      if (reason !== undefined) {
        this.#left.set(source.number, reason);
        continue;
      }
      if (
        this.#changed.has(source.number) || this.#removed.has(source.number)
      ) continue;
      const refused = this.#change(
        source,
        isRecord(entry) ? entry.becomes : null,
      );
      if (refused !== null) wrong(source.number, refused);
    }
    for (const number of this.kind === "text" ? remove : []) {
      const source = find(number);
      if (source === undefined) continue;
      this.#said.add(source.number);
      if (this.#changed.has(source.number)) {
        wrong(source.number, "it is changed and cannot be taken out too");
      } else if (source.held.includes(true)) {
        wrong(source.number, "it holds a photo or a sound and stays");
      } else this.#removed.add(source.number);
    }
    return { reasons, numbers };
  }

  /**
   * Explains the terms of each of [entries] on its card. One of everyday words is left, as is one
   * with a term the model is unsure of, and a meaning that would show an answer is left out.
   */
  #takeTerms(entries: readonly unknown[], batch: readonly Source[]): Faults {
    for (const entry of entries.filter(isRecord)) {
      const source = batch.find(({ number }) => number === entry.number);
      if (source === undefined || this.#said.has(source.number)) continue;
      this.#said.add(source.number);
      this.#left.set(source.number, "as_asked");
      const terms = (Array.isArray(entry.terms) ? entry.terms : [])
        .filter(isRecord);
      if (entry.words === EVERYDAY) continue;
      if (terms.some(({ known }) => known === UNSURE)) {
        this.#left.set(source.number, UNSURE);
        continue;
      }
      const shown = words(source);
      const blocks = explain(
        shown,
        terms.filter((one): one is Block & Term =>
          typeof one.term === "string" && typeof one.meaning === "string"
        ),
        (after) => tellsAnswer(shown, after) === null && !strays(source, after),
      );
      // What the card cannot take, as a text grown too long, leaves it as it was.
      if (blocks !== shown) this.#change(source, [{ blocks }]);
    }
    return { reasons: [], numbers: [] };
  }

  #change(source: Source, becomes: unknown): string | null {
    const plainer = this.#plainer.has(source.number);
    const most = plainer ? 1 : piecesOf(this.kind);
    if (!Array.isArray(becomes) || becomes.length === 0) {
      return `becomes must be a list of cards, or leave one of ${
        LEFT.join(", ")
      }`;
    }
    if (becomes.length > most) return `it may become at most ${most}`;
    // A split that leaves one card split nothing.
    if (this.kind === "split" && becomes.length === 1) return null;
    const made: Made[] = [];
    for (const [index, value] of becomes.entries()) {
      const read = madeOf(
        value,
        index === 0 ? source : null,
        this.ids,
        hasBreakTag(source.blocks),
      );
      if (typeof read === "string") return read;
      const owner = this.#fronts.get(read.key);
      if (
        made.some((piece) => piece.key === read.key) ||
        (owner !== undefined && owner !== source.number &&
          read.key !== source.key)
      ) return "its front is another card's too";
      if (plainer || this.kind === "easier" || this.kind === "shorter") {
        const after = blocksOut(parseCells(read.blocks) ?? []);
        const refused = tellsAnswer(source.shown, after) ??
          losesLimit(source.shown, after) ??
          (plainer ? saysMore(source.shown, after) : null);
        if (refused !== null) return refused;
      }
      // The user's own line may ask for them; a button never does.
      if ((plainer || this.kind !== "text") && strays(source, read.blocks)) {
        return "it now has letters of a language the card is not in";
      }
      made.push(read);
    }
    const [first] = made;
    const cells = made.length === 1 ? parseCells(first?.blocks) : null;
    if (
      cells !== null &&
      JSON.stringify(blocksOut(cells)) === JSON.stringify(source.shown)
    ) return null;
    for (const { key } of made) this.#fronts.set(key, source.number);
    this.#changed.set(source.number, made);
    return null;
  }

  #takeAdded(add: unknown): Faults {
    if (!Array.isArray(add)) {
      return { reasons: ["add must be a list of cards"], numbers: [] };
    }
    const reasons: string[] = [];
    for (const [index, value] of add.flatMap(apart).entries()) {
      if (this.#added.length >= MAX_ADDED) break;
      const read = madeOf(value, null, this.ids);
      if (typeof read === "string") reasons.push(`added ${index + 1}: ${read}`);
      // One that repeats a card is left out: sending it again would not make it new.
      else if (!this.#fronts.has(read.key)) {
        this.#fronts.set(read.key, 0);
        this.#added.push(read);
      }
    }
    return { reasons, numbers: [] };
  }

  /** The answer, in the order of the request's cards. */
  answer(): Refined {
    const ids = (numbers: ReadonlySet<number>) =>
      this.sources.flatMap(({ id, number }) => numbers.has(number) ? [id] : []);
    const changed: Refined["changed"][number][] = [];
    const added: Refined["added"][number][] = [];
    for (const source of this.sources) {
      const [first, ...rest] = this.#changed.get(source.number) ?? [];
      if (first === undefined) continue;
      changed.push({
        id: source.id,
        blocks: first.blocks,
        kept_media: source.blocks.flatMap((block, index) =>
          source.held[index] ? mediaOf(block) : []
        ),
      });
      for (const { blocks } of rest) {
        added.push({ id: uuidV7(this.ids), from: source.id, blocks });
      }
    }
    for (const { blocks } of this.#added) {
      added.push({ id: uuidV7(this.ids), from: null, blocks });
    }
    return {
      changed,
      added,
      removed: ids(this.#removed),
      not_done: ids(this.#failed),
    };
  }
}
