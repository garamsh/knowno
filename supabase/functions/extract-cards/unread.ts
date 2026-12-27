/**
 * The places of a photo whose writing could not be read (ADR 0311): what the model is asked for, and
 * how each is answered, as a line to show and the part of the photo to show with it.
 */

/** The most places one answer names. */
export const MAX_UNREAD = 3;

const ROWS = ["top", "middle", "bottom"] as const;
const COLUMNS = ["left", "center", "right"] as const;
const KINDS = ["handwriting", "print", "table", "formula", "picture"] as const;

type Row = (typeof ROWS)[number];
type Column = (typeof COLUMNS)[number];
type Kind = (typeof KINDS)[number];

/** A part of a photo shown upright, each number a share of its width or height from 0 to 1. */
export type Box = {
  readonly x: number;
  readonly y: number;
  readonly w: number;
  readonly h: number;
};

/** One place as it is answered; `box` is null when where it is could not be trusted. */
export type Unread = {
  readonly line: string;
  readonly kind: string;
  readonly box: Box | null;
};

/** The model writes a box in thousandths of the photo, which it is likelier to keep whole. */
const SCALE = 1000;

const EDGES = ["left", "top", "right", "bottom"] as const;

export const unreadSchema = {
  type: "array",
  maxItems: MAX_UNREAD,
  items: {
    type: "object",
    properties: {
      kind: { type: "string", enum: [...KINDS] },
      row: { type: "string", enum: [...ROWS] },
      column: { type: "string", enum: [...COLUMNS] },
      left: { type: "integer" },
      top: { type: "integer" },
      right: { type: "integer" },
      bottom: { type: "integer" },
    },
    required: ["kind", "row", "column", ...EDGES],
    additionalProperties: false,
  },
} as const;

/** What the output contract adds when a request asks for the places not read. */
export const UNREAD_CONTRACT = [
  "## Places not read",
  "",
  `The answer also holds "unread", before "cards": {"unread": [...], "cards": [...]}. It lists the places of the photo where there is writing to learn from that you could not read for sure, the one a learner would miss most first, at most ${MAX_UNREAD}, and [] when you read it all. No card rests on a guess at such a place. Writing the photo's edge or another thing covers is not listed, since no one can read it there.`,
  "",
  `Each place is {"kind", "row", "column", "left", "top", "right", "bottom"}: "kind" is ${
    KINDS.map((kind) => `"${kind}"`).join(", ")
  }; "row" ("top", "middle" or "bottom") and "column" ("left", "center" or "right") name the third of the photo its middle is in; and the four numbers are the edges of the box that holds it whole, in thousandths of the photo's width from its left edge and of its height from its top edge.`,
].join("\n");

const KIND_NAMES: Readonly<Record<Kind, string>> = {
  handwriting: "필기",
  print: "글씨",
  table: "표",
  formula: "수식",
  picture: "그림",
};

const PLACE_NAMES: Readonly<Record<Row, Readonly<Record<Column, string>>>> = {
  top: { left: "왼쪽 위", center: "위쪽", right: "오른쪽 위" },
  middle: { left: "왼쪽", center: "가운데", right: "오른쪽" },
  bottom: { left: "왼쪽 아래", center: "아래쪽", right: "오른쪽 아래" },
};

/** The places a reply lists; an entry that is not one is left out, never failing the cards. */
export function parseUnread(value: unknown): readonly Unread[] {
  if (!Array.isArray(value)) return [];
  return value.slice(0, MAX_UNREAD).flatMap((entry: unknown) => {
    if (typeof entry !== "object" || entry === null) return [];
    const fields: Record<string, unknown> = { ...entry };
    const kind = KINDS.find((known) => known === fields.kind);
    const row = ROWS.find((known) => known === fields.row);
    const column = COLUMNS.find((known) => known === fields.column);
    if (kind === undefined || row === undefined || column === undefined) {
      return [];
    }
    const name = KIND_NAMES[kind];
    return [{
      line: `${PLACE_NAMES[row][column]} ${topic(name)} 못 읽었어요`,
      kind: name,
      box: boxOf(fields, row, column),
    }];
  });
}

/** [noun] with the topic particle its last syllable takes. */
function topic(noun: string): string {
  const last = noun.charCodeAt(noun.length - 1) - 0xac00;
  return `${noun}${last % 28 === 0 ? "는" : "은"}`;
}

/** How far past a named box the answered one reaches on each side: a model's box is often off. */
const MARGIN = 0.08;
/** The largest share of the photo a box may take before the whole photo shows as much. */
const MAX_SHARE = 0.6;
/** How far a box's middle may lie outside the third it was said to be in. */
const SLACK = 0.1;

/**
 * The box [fields] names, widened, or null when it is not one inside the photo, takes most of it, or
 * lies elsewhere than the third the same entry names.
 */
function boxOf(
  fields: Record<string, unknown>,
  row: Row,
  column: Column,
): Box | null {
  const [left, top, right, bottom] = EDGES.map((edge) => {
    const at = fields[edge];
    return typeof at === "number" && at >= 0 && at <= SCALE ? at / SCALE : NaN;
  });
  // A comparison with NaN is false, so a missing edge refuses the box here.
  if (!(left < right && top < bottom)) return null;
  const inThird = (middle: number, third: number) =>
    middle >= third / 3 - SLACK && middle <= (third + 1) / 3 + SLACK;
  if (
    !inThird((left + right) / 2, COLUMNS.indexOf(column)) ||
    !inThird((top + bottom) / 2, ROWS.indexOf(row))
  ) return null;
  const x = Math.max(0, left - MARGIN);
  const y = Math.max(0, top - MARGIN);
  const w = Math.min(1, right + MARGIN) - x;
  const h = Math.min(1, bottom + MARGIN) - y;
  return w * h > MAX_SHARE
    ? null
    : { x: rounded(x), y: rounded(y), w: rounded(w), h: rounded(h) };
}

const rounded = (share: number) => Math.round(share * SCALE) / SCALE;
