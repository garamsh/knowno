import {
  type Cover,
  coverLines,
  covers,
  coverWords,
  iconCovers,
  neverWords,
  subjectCovers,
  unknownCovers,
} from "./cover-words";

export { type Cover, covers } from "./cover-words";

// Which picture a note's cover holds and how much of it is painted, as app/lib/deck/src/cover.dart
// and cover_tile.dart decide them on the phone (ADR 0325).

/** What the owner chose and what a card's text chose, each before its cover's name in the deck's stored icon. */
const chosen = "cover:";
const auto = "auto:";

/** What a deck stores as its icon once its owner chose [cover]. */
export const chosenCoverKey = (cover: Cover) => `${chosen}${cover}`;

/** What a deck stores as its icon once its cards chose [cover] ([coverOfCards]). */
export const autoCoverKey = (cover: Cover) => `${auto}${cover}`;

/**
 * The cover of the note [id] named [name]: the one its owner chose in [icon], a tile's icon of
 * before the covers included; else the one its name says; its [subject], chosen when publishing;
 * the one its cards chose in [icon]; and else one of those of a note nothing is known of, the same
 * for the same [id]. A key this version does not know counts as none.
 */
export function coverOf({
  id,
  name,
  icon,
  subject,
}: {
  id: string;
  name: string;
  icon?: string | null;
  subject?: string | null;
}): Cover {
  return (
    keyed(icon, chosen) ??
    listed(iconCovers, icon) ??
    coverOfName(name) ??
    listed(subjectCovers, subject) ??
    keyed(icon, auto) ??
    unknownCover(id)
  );
}

/** What a screen reader calls each cover among the choices of one, as the phone's `coverName`. */
export const coverNames: Record<Cover, string> = {
  teapot: "주전자",
  daruma: "다루마",
  lantern: "홍등",
  "word-cards": "낱말카드",
  fan: "부채",
  eraser: "지우개",
  inkstone: "벼루",
  "comb-pot": "토기",
  camel: "낙타",
  lighthouse: "등대",
  "coin-purse": "동전지갑",
  peas: "완두",
  candle: "양초",
  yoyo: "요요",
  abacus: "주판",
  mortar: "약절구",
  stamp: "도장",
  "old-monitor": "옛 모니터",
  janggu: "장구",
  bundle: "보따리",
  "answer-sheet": "답안지",
  acorn: "도토리",
  mushroom: "버섯",
  radish: "순무",
  shell: "조개",
  mitten: "벙어리장갑",
  snail: "달팽이",
};

/** The cover [value] names; null for none this version knows. */
export const parseCover = (value: unknown): Cover | null =>
  covers.find((cover) => cover === value) ?? null;

function keyed(icon: string | null | undefined, prefix: string): Cover | null {
  if (!icon?.startsWith(prefix)) return null;
  return parseCover(icon.slice(prefix.length));
}

const listed = (table: Partial<Record<string, Cover>>, key: string | null | undefined) =>
  key && Object.hasOwn(table, key) ? table[key] : null;

/**
 * The cover whose longest word in [name] is the longest of all; null where two covers' are, where
 * there is none, and for a name that is no study note's. A cover's weak words count only where no
 * cover's words are in the name, and none counts inside one of its `not`. A space at a word's end
 * stands for the end of a word of the name.
 */
export function coverOfName(name: string): Cover | null {
  const plain = name
    .normalize("NFC")
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();
  const text = ` ${plain} `;
  if (neverWords.some((word) => text.includes(word))) return null;
  for (const list of ["words", "weak"] as const) {
    let longest = 0;
    let cover: Cover | null = null;
    for (const each of covers) {
      const { [list]: words = [], not = [] } = coverWords[each] ?? {};
      const open = not.reduce((rest, word) => rest.replaceAll(word, "\n"), text);
      const length = Math.max(
        0,
        ...words.filter((word) => open.includes(word)).map((word) => word.trim().length),
      );
      if (length > longest) [longest, cover] = [length, each];
      else if (length > 0 && length === longest) cover = null;
    }
    if (longest > 0) return cover;
  }
  return null;
}

/** The fewest cards that say what a note is of. */
const fewestCards = 4;

const kana = /[\u3041-\u3096\u30a1-\u30fa]/;
const hangul = /[\uac00-\ud7a3]/;
const latinWord = /[a-z]{3}/;
const englishOnly = /^[A-Za-z\d\s.,!?'’()/~-]+$/;
const notEnglish = /[\u00c0-\u024f]|^(?:el|la|los|las|un|una|le|les|une|der|das|il|lo|gli|os) /i;
const formula =
  /[\u221a\u222b\u2211]|\\(?:frac|sqrt|int|sum)|[a-z\d)] ?[+*/^-] ?[a-z\d(].*=|=.*[a-z\d)] ?[+*/^-] ?[a-z\d(]/;

/**
 * The cover more than half of [cards], each side as plain text, say: Japanese by the kana of a
 * front, English by an English front over a Korean back, and mathematics by a formula. Null for
 * fewer than four, and where no more than half agree.
 */
export function coverOfCards(cards: readonly { front: string; back: string }[]): Cover | null {
  if (cards.length < fewestCards) return null;
  const most = (says: (card: { front: string; back: string }) => boolean) =>
    cards.filter(says).length * 2 > cards.length;
  if (most(({ front }) => kana.test(front))) return "daruma";
  if (most(({ front, back }) => formula.test(front) || formula.test(back))) return "abacus";
  const english = ({ front, back }: { front: string; back: string }) =>
    englishOnly.test(front) && latinWord.test(front) && hangul.test(back);
  if (most(english) && !cards.some(({ front }) => notEnglish.test(front))) return "teapot";
  return null;
}

/** The cover of a note nothing is known of whose hash with [id] is the highest, so that a cover added to them changes only the notes it takes. */
function unknownCover(id: string): Cover {
  const hashes = unknownCovers.map((cover) => hash(`${cover} ${id}`));
  return unknownCovers[hashes.indexOf(Math.max(...hashes))] ?? covers[0];
}

/** 32-bit FNV-1a over [text], which is ASCII. */
function hash(text: string): number {
  let value = 0x811c9dc5;
  for (let i = 0; i < text.length; i += 1) {
    value = Math.imul(value ^ text.charCodeAt(i), 0x01000193) >>> 0;
  }
  return value;
}

/** The side of the square the covers are drawn on. */
const box = 240;

/** How far [cover]'s cut moves, as a percentage of its width, to leave [share] of its area painted. */
export function coverLine(cover: Cover, share: number): string {
  const lines = coverLines[cover];
  const at = Math.min(1, Math.max(0, share)) * (lines.length - 1);
  const step = Math.floor(at);
  const from = lines[step] ?? 0;
  const line = from + ((lines[step + 1] ?? from) - from) * (at - step);
  return `${String(Math.round((line / box) * 10_000) / 100)}%`;
}

/** Where [cover]'s column stands in the one file of them, as a background position. */
export const coverColumn = (cover: Cover) =>
  `${String(Math.round((covers.indexOf(cover) / (covers.length - 1)) * 100_000) / 1000)}%`;
