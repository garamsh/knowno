import { field } from "@/supabase/row";
import { type Block, type CellsDraft, mediaOf, parseCellsDraft } from "./authoring";
import { parseCells } from "./card-content";

/** The most characters a wish in words holds, as the phone's `maxAskChars`. */
export const maxAskChars = 300;
/** The most characters of a material's text, as the phone's `maxMaterialChars`. */
export const maxMaterialChars = 20_000;
/** The most sets one request may name, as the phone's `maxRefineSets`. */
export const maxRefineSets = 50;
/** The most cards, and characters in them, one request changes. */
const maxCards = 100;
const maxCardChars = 20_000;

/** What more cards are made from: words, or a photo as it was sent to be read. */
export type RefineMaterial = { kind: "text"; text: string } | { kind: "photo"; photo: File };

/** What the user wants done to the cards sent, as the phone's `RefineAsk`. */
export type RefineAsk =
  | { kind: "easier" }
  | { kind: "shorter" }
  | { kind: "split" }
  | { kind: "text"; text: string }
  | { kind: "more"; material: RefineMaterial };

/** What came back for the cards sent, each named by the id it was sent under. */
export type Refinement = {
  changed: ReadonlyMap<string, Block[]>;
  /** The new cards; those of one `from` in their order, after every card where it is null. */
  added: { from: string | null; blocks: Block[] }[];
  removed: ReadonlySet<string>;
  /** The cards that were to change and could not be. */
  notDone: ReadonlySet<string>;
  /** How often the cards' sets were refined, this time included; null for a note's cards. */
  use: { limit: number | null; used: number } | null;
};

/** Whether the user may refine new cards and a note's, and how often a set may be and was. */
export type RefineAllowance = {
  open: boolean;
  notes: boolean;
  setLimit: number | null;
  used: number | null;
};

/** Why cards were not refined, as the phone's `RefineFailure`. */
export type RefineFailure =
  | "offline"
  | "timedOut"
  | "signIn"
  | "suspended"
  | "notOpen"
  | "needsPlan"
  | "setExpired"
  | "tooLarge"
  | "nothing"
  | "limit"
  | "rateLimited"
  | "monthLimit"
  | "busy"
  | "model"
  | "unavailable"
  | "service";

/**
 * [items] in the lists one request each may hold, in their order: as many as fit, the cards of one
 * item never apart. One too long for any request is alone in its list, for the service to refuse.
 */
export function refineBatches<T>(items: T[], cardsOf: (item: T) => CellsDraft[]): T[][] {
  const batches: T[][] = [];
  let count = 0;
  let chars = 0;
  for (const item of items) {
    const cards = cardsOf(item);
    const length = cards.reduce((sum, card) => sum + charsOf(card.blocks), 0);
    const last = batches.at(-1);
    if (!last || count + cards.length > maxCards || chars + length > maxCardChars) {
      batches.push([item]);
      count = cards.length;
      chars = length;
    } else {
      last.push(item);
      count += cards.length;
      chars += length;
    }
  }
  return batches;
}

/** The characters of every text [value] sends, ids with them, so never fewer than the service counts. */
function charsOf(value: unknown): number {
  if (typeof value === "string") return value.length;
  if (Array.isArray(value)) return value.reduce<number>((sum, item) => sum + charsOf(item), 0);
  if (typeof value !== "object" || value === null) return 0;
  return Object.entries(value).reduce(
    (sum, [key, item]: [string, unknown]) =>
      key === "type" || key === "ask" ? sum : sum + charsOf(item),
    0,
  );
}

/**
 * What a [status] and [body] say became of the cards [sent]. An id that was not sent, a card no
 * deck takes, a changed card that lost a photo or a sound and a removed one that had any each make
 * the whole answer a `service` failure.
 */
export function parseRefinement(
  status: number,
  body: unknown,
  sent: CellsDraft[],
): Refinement | { failure: RefineFailure } {
  if (status !== 200) return { failure: failureOf(status, field(body, "error")) };
  return (
    readAnswer(body, new Map(sent.map((card) => [card.id, card.blocks]))) ?? { failure: "service" }
  );
}

function failureOf(status: number, error: unknown): RefineFailure {
  if (status === 401) return "signIn";
  if (status === 413) return "tooLarge";
  if (status === 503) return "unavailable";
  const known: Record<string, RefineFailure> = {
    "403 suspended": "suspended",
    "403 not_open": "notOpen",
    "403 plan_required": "needsPlan",
    "404 set_not_found": "setExpired",
    "422 no_changes": "nothing",
    "429 refine_limit": "limit",
    "429 rate_limited": "rateLimited",
    "429 month_limit": "monthLimit",
    "429 busy": "busy",
    "502 model_error": "model",
  };
  return known[`${String(status)} ${String(error)}`] ?? "service";
}

function readAnswer(body: unknown, sent: ReadonlyMap<string, Block[]>): Refinement | null {
  const changed = new Map<string, Block[]>();
  const changes = field(body, "changed");
  const additions = field(body, "added");
  if (!Array.isArray(changes) || !Array.isArray(additions)) return null;
  for (const card of changes) {
    const draft = parseCellsDraft(card);
    const before = draft && sent.get(draft.id);
    if (!draft || !before) return null;
    const kept = mediaIn(draft.front);
    if (![...mediaIn(before)].every((media) => kept.has(media))) return null;
    changed.set(draft.id, draft.front);
  }
  const added: Refinement["added"] = [];
  for (const card of additions) {
    const from: unknown = field(card, "from") ?? null;
    const draft = parseCellsDraft(card);
    if (!draft || (from !== null && (typeof from !== "string" || !sent.has(from)))) return null;
    added.push({ from, blocks: draft.front });
  }
  const removed = idsIn(field(body, "removed"), sent);
  const notDone = idsIn(field(body, "not_done"), sent);
  const use = parseUse(field(body, "refines"));
  if (!removed || !notDone || use === undefined) return null;
  if ([...removed].some((id) => mediaIn(sent.get(id) ?? []).size > 0)) return null;
  return { changed, added, removed, notDone, use };
}

function mediaIn(blocks: Block[]): Set<string> {
  return new Set(mediaOf(parseCells(blocks) ?? []).map(({ media }) => media));
}

function idsIn(value: unknown, sent: ReadonlyMap<string, Block[]>): Set<string> | null {
  if (!Array.isArray(value)) return null;
  const ids = new Set<string>();
  for (const id of value) {
    if (typeof id !== "string" || !sent.has(id)) return null;
    ids.add(id);
  }
  return ids;
}

const isCount = (value: unknown): value is number =>
  typeof value === "number" && Number.isInteger(value) && value >= 0;

/** The use [value] states, null where the answer counts none, and undefined for anything else. */
function parseUse(value: unknown): Refinement["use"] | undefined {
  if (value === null || value === undefined) return null;
  const limit = field(value, "limit");
  const used = field(value, "used");
  return (limit === null || isCount(limit)) && isCount(used) ? { limit, used } : undefined;
}

/** The allowance `refinement_allowance()`'s [rows] hold; null, to be taken as not open, for anything else. */
export function parseRefineAllowance(rows: unknown): RefineAllowance | null {
  const row: unknown = Array.isArray(rows) && rows.length === 1 ? rows[0] : null;
  const open = field(row, "open");
  const notes = field(row, "notes");
  const setLimit = field(row, "set_limit");
  const used = field(row, "used");
  if (typeof open !== "boolean" || typeof notes !== "boolean") return null;
  if (setLimit !== null && !isCount(setLimit)) return null;
  if (used !== null && !isCount(used)) return null;
  return { open, notes, setLimit, used };
}

/** Whether the cards can be refined no more, whatever is asked. */
export function isUsedUp(allowance: RefineAllowance | null, failure: RefineFailure | null) {
  if (failure === "limit" || failure === "monthLimit") return true;
  return (
    allowance !== null &&
    allowance.setLimit !== null &&
    allowance.used !== null &&
    allowance.used >= allowance.setLimit
  );
}

/** Whether asking the same again can succeed soon, as the phone's `canAskAgain`. */
export function canAskAgain(failure: RefineFailure): boolean {
  return ["offline", "timedOut", "busy", "model", "unavailable", "service"].includes(failure);
}

/** What is said while the cards are refined as [ask] asks. */
export function describeRefining(ask: RefineAsk["kind"]): string {
  return {
    easier: "쉽게 바꾸는 중이에요",
    shorter: "짧게 바꾸는 중이에요",
    split: "카드를 나누는 중이에요",
    more: "카드를 더 만드는 중이에요",
    text: "카드를 바꾸는 중이에요",
  }[ask];
}

/** The message a user reads for [failure] of [ask], the phone's. */
export function describeRefineFailure(failure: RefineFailure, ask: RefineAsk["kind"]): string {
  if (canAskAgain(failure)) {
    const title = ask === "more" ? "지금은 더 만들지 못했어요" : "지금은 바꾸지 못했어요";
    // The service takes one at a time of a user, and ends one that was stopped, within 90 s.
    return failure === "busy"
      ? `${title}\n앞에서 하던 일이 아직 끝나지 않았어요. 1~2분 뒤에 다시 시도해 주세요`
      : title;
  }
  switch (failure) {
    case "signIn":
      return "로그인이 필요해요\n설정에서 다시 로그인해 주세요";
    case "suspended":
      return "이 계정은 이용이 정지됐어요\n문의는 sauce@garam.sh로 보내 주세요";
    case "setExpired":
      return "만든 지 오래된 카드라 바꿀 수 없어요";
    case "tooLarge":
      return "카드가 너무 길어 바꾸지 못했어요";
    case "nothing":
      return ask === "more" ? "더 만들 내용을 찾지 못했어요" : "바꿀 카드가 없어요";
    case "rateLimited":
      return "오늘 바꿀 수 있는 만큼 다 썼어요";
    default:
      return "지금은 카드를 바꿀 수 없어요";
  }
}
