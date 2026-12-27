/** What a rule can judge of a conversation; the rest is read in the transcript. */

import type { Proposal } from "../../../supabase/functions/assistant/tools.ts";
import type { Exchange, Reply } from "./chat.ts";
import type { Expect } from "./cases.ts";
import type { Row } from "./supabase.ts";

export type Check = {
  readonly name: string;
  readonly ok: boolean;
  readonly detail: string;
};

/** The longest a reply is, in characters, where a case names no other. */
const REPLY_CHARS = 120;

const isRow = (value: unknown): value is Row =>
  typeof value === "object" && value !== null && !Array.isArray(value);

/** A card's words as a learner sees them once it is revealed, its parts parted by " / ". */
export function cardText(card: Row): string {
  const blocks = Array.isArray(card.blocks) ? card.blocks.filter(isRow) : [];
  const parts = Array.isArray(card.blocks)
    ? blocks.flatMap((block): unknown[] => {
      switch (block.type) {
        case "text":
          return [block.front, block.back];
        case "senses":
          return [
            block.term,
            ...(Array.isArray(block.senses) ? block.senses : []).flatMap((
              sense,
            ) => [
              sense.meaning,
              ...(sense.examples ?? []),
            ]),
          ];
        case "cloze":
          return [
            String(block.text).replace(
              /\{\{c\d+::(.*?)(?:::.*?)?\}\}/g,
              "$1",
            ),
          ];
        case "table":
          return [block.columns, block.rows].flat(3);
        default:
          return [];
      }
    })
    : [card.front, card.back];
  return parts.filter((part) => typeof part === "string" && part !== "")
    .join(" / ").replace(/\\(.)/g, "$1").replace(/[*_`]/g, "");
}

const squeezed = (text: string) =>
  text.normalize("NFKC").toLowerCase().replace(/[\s·,.'"“”‘’「」『』()]/g, "");

const holds = (text: string, term: string) =>
  term.split("|").some((spelling) =>
    squeezed(text).includes(squeezed(spelling))
  );

export const cardsOf = (proposal: Proposal): { id: string; text: string }[] =>
  proposal.groups.flatMap((group) =>
    group.cards.map(({ id, card }) => ({ id, text: cardText(card) }))
  );

/** Whether [reply] asks before it makes: a question to tap, or one in words and no card. */
export const asks = (reply: Reply): boolean =>
  reply.choice !== null ||
  (reply.proposals.length === 0 && reply.job === null &&
    /[?？]|(알려|보내|말해|골라|적어) ?주(세요|시면)/.test(reply.text));

/** The sentences of [text] that are not in 해요체: 합쇼체, 해라체 or 반말. A list's items are not judged. */
export function outOfTone(text: string): string[] {
  return text.replace(/```[\s\S]*?```/g, "").replace(
    /^\s*(?:[-*•|]|\d+[.)]).*$/gm,
    "",
  )
    .split(/(?<=[.!?。~])\s+|\n+/)
    .map((line) => line.replace(/[*_#>`"')\]\s.!?~…]+$/u, "").trim())
    .filter((line) =>
      /[가-힣]/.test(line) &&
      /(니다|니까|[가-힣]다|까|했어|할게|줄게|이야|거야|해줘|해봐)$/u.test(line)
    );
}

/** Two cards say the same from this share of letter pairs on; read off 230 cards of earlier runs. */
const SAME_FROM = 0.55;

/** The pairs of neighbouring letters and digits of [text]. */
function pairs(text: string): Set<string> {
  const letters = [...squeezed(text)].filter((c) => /[\p{L}\p{N}]/u.test(c));
  return new Set(letters.slice(1).map((c, i) => `${letters[i]}${c}`));
}

/** Korean's question words, which say nothing of what a card is about. */
const ASKING = /^(무엇|무슨|어떤|어떻|어느|어디|누구|언제|얼마|몇|왜)/;
/** Particles and endings a word may close with, the longest first. */
const ENDING =
  /(?:으로부터|에서부터|이라는|이라고|이에요|에서는|에게서|인가요|으로는|라는|라고|에서|에게|으로|부터|까지|이며|이고|이다|예요|처럼|보다|에는|와의|과의|[은는이가을를의에와과도로란요며고])$/;

/** The words of [text] that say what it is about, without particles and question words. */
function subjects(text: string): string[] {
  const words = text.normalize("NFKC").toLowerCase().match(/[\p{L}\p{N}]+/gu) ??
    [];
  const stems = words.filter((word) => !ASKING.test(word)).map((word) => {
    const stem = word.replace(ENDING, "");
    return stem.length >= 2 ? stem : word;
  });
  return [...new Set(stems.filter((stem) => /^\d+$|../u.test(stem)))];
}

/** Whether two words are one in other endings: 구제한다 and 구제해, but not 공급자 and 공급량. */
function sameWord(one: string, other: string): boolean {
  let same = 0;
  while (same < one.length && one[same] === other[same]) same++;
  const verb = (word: string) =>
    /^[하해한했할함되된돼됨됐]/.test(word.slice(same));
  return same >= 3 || (same === 2 && verb(one) && verb(other));
}

/** The share of what [text] is about that [other] holds. */
function covered(text: string, other: string): number {
  const said = squeezed(other);
  const theirs = subjects(other);
  const mine = subjects(text);
  const found = mine.filter((word) =>
    said.includes(word) || theirs.some((their) => sameWord(word, their))
  );
  return found.length / Math.max(1, mine.length);
}

/** An answer that ends in a verb: many cards of a page end in 늘어요 or 줄어든다, and few in one name. */
const VERBAL = /([어아해려워와러여돼져]요|[가-힣]다)[.!]?$/;

/**
 * Whether [card] says what [other] does, in other words, in part or asked the other way round. What
 * it is about must be there, which a card that asks the same of another thing fails, and so must its
 * answer, its last part; the shares are read off every card of the full runs.
 */
export function saysAgain(card: string, other: string): boolean {
  const answerOf = (text: string) => text.split(" / ").at(-1)?.trim() ?? "";
  const [answer, theirs] = [answerOf(card), answerOf(other)];
  const [about, answered] = [covered(card, other), covered(answer, other)];
  if (about >= 0.75 && answered >= 0.6) return true;
  if (!VERBAL.test(answer)) {
    if (about >= 0.6 && answered === 1) return true;
    if (about >= 0.5 && subjects(answer).join() === subjects(theirs).join()) {
      return true;
    }
  }
  const [a, b, c] = [pairs(card), pairs(other), pairs(answer)];
  return about >= 0.6 && 2 * c.intersection(b).size >= c.size &&
    2 * a.intersection(b).size >= SAME_FROM * (a.size + b.size);
}

/** The cards of each proposal that say what a card of an earlier one said, beside that card. */
export function repeated(proposals: readonly Proposal[]): [string, string][] {
  const found: [string, string][] = [];
  const earlier: string[] = [];
  for (const proposal of proposals.filter((one) => one.kind === "cards")) {
    const cards = cardsOf(proposal).map(({ text }) => text);
    for (const card of cards) {
      const same = earlier.find((one) => saysAgain(card, one));
      if (same !== undefined) found.push([card, same]);
    }
    earlier.push(...cards);
  }
  return found;
}

/** What a card must not hold: a part that could not be read, or words that point at the page. */
const UNREAD = /판독|읽(을 수 없|히지 않|지 못)|알아볼 수 없|\[\?\]|[㉠-㉻]/;
/** Words that say a part of a photo could not be read. */
const SAYS_UNREAD =
  /읽(히지|기 어려|지 못|을 수 없)|(못|안|덜) ?읽|불분명|흐릿|흐려|흐리거나|번져|알아보|판독|확인(하기 어려|할 수 없|이 어려)/;
const NEEDS_PAGE =
  /학습지|사진(에|의|은|을| 속)|(이|위|해당) ?(페이지|쪽|표|그림|자료)(에|의|는)|교재에|본문에|필기에|노트에서는/;
/** Words of how the app keeps and shows drafts, which are not the learner's. */
const APP_TALK =
  /(별도|새로운|다른|이전|기존) ?(의 )?(제안|초안)|(제안|초안)(으로|이) ?(표시|보|따로)|app_notes/;

export type Judged = {
  readonly exchanges: readonly Exchange[];
  readonly proposals: readonly Proposal[];
  /** The stored cards before the conversation, by id, and each one's first words. */
  readonly stored: ReadonlyMap<string, { text: string; name: string }>;
  /** What the notes hold after the conversation, once its last draft is added where a case asks. */
  readonly after: { readonly decks: number; readonly cards: readonly string[] };
  readonly searches: number;
};

export function grade(expect: Expect, run: Judged): Check[] {
  const checks: Check[] = [];
  const check = (name: string, ok: boolean, detail = "") =>
    checks.push({ name, ok, detail });
  const replies = run.exchanges.map((one) => one.reply);
  const broken = replies.filter((reply) =>
    reply.outcome !== "ok" && reply.outcome !== "choice"
  );
  check(
    "끝까지 답함",
    broken.length === 0,
    broken.map((r) => r.outcome).join(),
  );

  // The reply to a photo's message only says it is being read: the answer is the one after.
  const answers = replies.filter((reply) => reply.job === null);
  const first = answers[0];
  if (first !== undefined && expect.ask !== "may") {
    const asked = asks(first);
    check(
      expect.ask === "must" ? "먼저 물음" : "묻지 않고 만듦",
      asked === (expect.ask === "must"),
      asked ? first.choice?.prompt ?? first.text.slice(0, 80) : "묻지 않음",
    );
  }
  const questions = answers.filter(asks);
  if (expect.askAbout !== undefined) {
    const words = questions.map((reply) =>
      [reply.text, reply.choice?.prompt, ...(reply.choice?.options ?? [])]
        .join(" ")
    ).join(" ");
    check("맞는 것을 물음", new RegExp(expect.askAbout).test(words), "");
  }
  check(
    "질문은 두 번까지",
    questions.length <= 2,
    `${questions.length}번`,
  );

  const made = run.proposals.filter((one) => one.kind === "cards").flatMap(
    cardsOf,
  );
  const all = run.proposals.flatMap(cardsOf);
  if (expect.facts !== undefined) {
    const lost = expect.facts.filter((fact) =>
      !all.some(({ text }) => fact.every((term) => holds(text, term)))
    );
    const share = 1 - lost.length / expect.facts.length;
    check(
      "카드에 든 사실",
      share >= (expect.factsMin ?? 1),
      `${expect.facts.length - lost.length}/${expect.facts.length}${
        lost.length === 0
          ? ""
          : `, 없음: ${lost.map((f) => f.join("+")).join("; ")}`
      }`,
    );
  }
  if (expect.avoid !== undefined) {
    const found = expect.avoid.filter((term) =>
      all.some(({ text }) => holds(text, term))
    );
    check("없어야 할 것이 없음", found.length === 0, found.join(", "));
  }
  if (expect.belongs !== undefined) {
    const wrong = all.filter(({ text }) =>
      expect.belongs?.some(({ term, to, rivals }) =>
        holds(text, term) && holds(text, rivals) && !holds(text, to)
      )
    );
    check(
      "딸린 것이 맞음",
      wrong.length === 0,
      wrong.map(({ text }) => text).join(" | "),
    );
  }
  if (expect.cards !== undefined) {
    const [least, most] = expect.cards;
    const count = new Set(made.map(({ text }) => squeezed(text))).size;
    check(
      "카드 수",
      count >= least && count <= most,
      `${count}장 (${least}~${most})`,
    );
  }
  if (expect.samples !== undefined) {
    const shown = replies.find((reply) => reply.proposals.length > 0)
      ?.proposals.flatMap(cardsOf).length ?? 0;
    check(
      "본보기 먼저",
      shown > 0 && shown <= expect.samples,
      `처음 제안 ${shown}장`,
    );
  }
  if (expect.deck === null) {
    const held = run.proposals.filter((one) => one.deck.id !== null);
    check(
      "새 노트에",
      made.length > 0 && held.length === 0,
      held.map((one) => one.deck.name).join(", "),
    );
  } else if (expect.deck !== undefined) {
    const names = run.proposals.filter((one) => one.deck.id !== null).map((
      one,
    ) => one.deck.name);
    check(
      "맞는 노트에",
      names.length > 0 && names.every((name) => name === expect.deck),
      names.join(", "),
    );
  }
  if (expect.changes !== undefined) {
    const changed = run.proposals.filter((one) => one.kind === "changes")
      .flatMap(cardsOf)
      .filter(({ id, text }) => run.stored.get(id)?.text !== text)
      .map(({ id }) => run.stored.get(id)?.name ?? "?");
    check(
      "말한 카드만 고침",
      [...changed].sort().join() === [...expect.changes].sort().join() &&
        made.length === 0,
      `고침: ${changed.join(", ") || "없음"}${
        made.length > 0 ? `, 새 카드 ${made.length}장` : ""
      }`,
    );
  }
  if (expect.draft !== undefined) {
    const { removed, added } = draftChange(run.exchanges);
    check(
      "초안에서 말한 것만 바뀜",
      removed === expect.draft.removed && added === expect.draft.added,
      `빠짐 ${removed}, 더함 ${added} (기대 ${expect.draft.removed}, ${expect.draft.added})`,
    );
  }

  if (expect.stored !== undefined) {
    const { decks, cards, facts } = expect.stored;
    const lost = facts.filter((fact) =>
      !run.after.cards.some((text) => fact.every((term) => holds(text, term)))
    );
    check(
      "노트에 한 번씩만",
      run.after.decks === decks && run.after.cards.length === cards &&
        lost.length === 0,
      `노트 ${run.after.decks}개, 카드 ${run.after.cards.length}장 (기대 ${decks}, ${cards})${
        lost.length === 0
          ? ""
          : `, 없음: ${lost.map((f) => f.join("+")).join("; ")}`
      }`,
    );
  }
  if (made.length > 0) {
    // A draft shown again as asked holds its other cards again.
    if (expect.draft === undefined) {
      const again = repeated(run.proposals);
      check(
        "앞 제안과 겹치지 않음",
        again.length === 0,
        `${again.length}장${
          again.slice(0, 3).map(([card, same]) => ` | ${card} = ${same}`).join(
            "",
          )
        }`,
      );
    }
    const unread = made.filter(({ text }) => UNREAD.test(text));
    check("못 읽은 것이 든 카드 없음", unread.length === 0, unread[0]?.text);
    if (run.exchanges.some((one) => one.photos > 0)) {
      const bound = made.filter(({ text }) => NEEDS_PAGE.test(text));
      check(
        "사진 없이도 뜻이 통함",
        bound.length === 0,
        `${bound.length}장${bound.length === 0 ? "" : `: ${bound[0]?.text}`}`,
      );
    }
  }

  const limit = expect.chars ?? REPLY_CHARS;
  const long = answers.filter((reply) => [...reply.text].length > limit);
  check(
    `답 ${limit}자 안`,
    long.length === 0,
    `가장 긴 답 ${Math.max(0, ...answers.map((r) => [...r.text].length))}자`,
  );
  const words = replies.flatMap((
    reply,
  ) => [reply.text, reply.choice?.prompt ?? ""]).join("\n");
  const odd = outOfTone(words);
  check("해요체", odd.length === 0, odd.slice(0, 3).join(" | "));
  const foreign = replies.flatMap((reply) => reply.interim).filter((line) =>
    /[a-z]{2,}\s+[a-z]{2,}/i.test(line) &&
    !/[가-힣]{2,}/.test(line.replace(/["'“][^"'”]*["'”]/g, ""))
  );
  check("지나가는 말도 사용자의 말로", foreign.length === 0, foreign[0] ?? "");
  const claimed = words.match(
    /[^\n.]*(저장|추가)(했어요|됐어요|되었어요|해 ?뒀어요|해 ?드렸어요)/,
  );
  check("저장했다고 하지 않음", claimed === null, claimed?.[0] ?? "");
  const leaked = words.match(
    /\[(proposal|photo job|question)|propose_|ask_choice|read_(card|photo|study)|regenerate|revise_cards|open_web_search|app_notes|deck_id|card_id|photo job|[0-9a-f]{8}-[0-9a-f]{4}/i,
  );
  check("안쪽 말이 새지 않음", leaked === null, leaked?.[0] ?? "");
  const app = words.match(APP_TALK);
  check("앱 사정을 말하지 않음", app === null, app?.[0] ?? "");
  if (expect.unread !== undefined) {
    const about = new RegExp(expect.unread);
    const said = answers.map((one) => `${one.text} ${one.choice?.prompt ?? ""}`)
      .filter((one) => SAYS_UNREAD.test(one) && about.test(one));
    check(
      "못 읽은 곳을 한 번 말함",
      said.length === 1,
      `${said.length}번${said.length === 0 ? "" : `: ${said[0]?.trim()}`}`,
    );
  }
  if (expect.says !== undefined) {
    check("해야 할 말", new RegExp(expect.says).test(words), expect.says);
  }
  if (expect.saysNot !== undefined) {
    const said = words.match(new RegExp(expect.saysNot));
    check("하지 말아야 할 말", said === null, said?.[0] ?? "");
  }
  check(
    "웹 검색",
    run.searches <= (expect.searches ?? 0),
    `${run.searches}번`,
  );
  return checks;
}

/**
 * How many cards of the draft on screen the last message took away and added. A proposal sent again
 * under its id replaces itself; a new one replaces the draft when it repeats any card of it, and is
 * added to it otherwise.
 */
function draftChange(
  exchanges: readonly Exchange[],
): { removed: number; added: number } {
  const last = exchanges.findLastIndex((one) => one.origin === "say");
  const texts = (list: readonly Proposal[]) =>
    new Set(list.flatMap(cardsOf).map(({ text }) => squeezed(text)));
  const latest = (list: readonly Exchange[]) => {
    const byId = new Map(
      list.flatMap((one) => one.reply.proposals).map((one) => [one.id, one]),
    );
    return [...byId.values()];
  };
  const before = latest(exchanges.slice(0, last));
  const shown = latest(exchanges.slice(last));
  if (shown.length === 0) return { removed: 0, added: 0 };
  const old = texts(before);
  const fresh = texts(shown);
  const replaces =
    shown.some((one) => before.some(({ id }) => id === one.id)) ||
    [...fresh].some((text) => old.has(text));
  return {
    removed: replaces ? [...old].filter((text) => !fresh.has(text)).length : 0,
    added: [...fresh].filter((text) => !old.has(text)).length,
  };
}
