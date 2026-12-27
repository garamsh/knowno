/**
 * A message request read (ADR 0190, ADR 0195, ADR 0301): its turns as the model reads them, the
 * drafts, photo jobs and photos they hold and the note open, with a resent reply shortened.
 */

import type { IdSource } from "../_shared/cards.ts";
import type { Added } from "./added.ts";
import { readCard } from "../_shared/input.ts";
import { MAX_JOB_PHOTOS } from "./jobs.ts";
import { isRecord, UUID } from "./answer.ts";
import type { Turn } from "./providers.ts";
import {
  type Choice,
  parseChoice,
  parseProposal,
  type Proposal,
} from "./tools.ts";

/** The most turns a request carries; the client keeps the rest of the chat. */
export const MAX_TURNS = 40;
/**
 * The longest a user turn's text may be, as `private.assistant_jobs` holds a job's instructions, and
 * the length an assistant turn's is shortened to.
 */
export const MAX_TURN_TEXT = 4000;
/** The most characters the conversation's drafts take, the latest described in full first. */
export const MAX_DESCRIBED = 40_000;
/** The most characters of a card's front a draft's shorter description shows. */
const FRONT_SHOWN = 80;

/**
 * A piece of a turn before it is written out: words, a draft or a question shown, a photo job
 * started, or photos attached.
 */
type Part =
  | { readonly kind: "said"; readonly text: string }
  | { readonly kind: "draft"; readonly proposal: Proposal }
  | { readonly kind: "asked"; readonly choice: Choice }
  | { readonly kind: "job"; readonly id: string; readonly photos: number }
  | { readonly kind: "attached"; readonly photos: readonly string[] };

/** A turn read. What an assistant turn showed is a part of the user turn after it, in its place. */
type Read = {
  readonly role: "user" | "assistant";
  readonly parts: readonly Part[];
};

/** Photos the user attached that no job reads, and what they wrote with them. */
export type Unread = {
  readonly photos: readonly string[];
  readonly text: string;
  /** Whether 말랑이 has replied since, and so already said what became of them. */
  readonly answered: boolean;
};

/**
 * A message request read: the turns, written out by `writeTurns`; the proposals they hold, each in
 * its latest version; the photo jobs they started, oldest first; the latest photos attached, when
 * no job after them reads them; the note open and the user's time zone.
 */
export type Incoming = {
  readonly turns: readonly Read[];
  readonly proposals: readonly Proposal[];
  readonly jobs: readonly string[];
  readonly unread: Unread | null;
  readonly deckId: string | null;
  readonly timeZone: string | null;
};

/** What the conversation held after the photo job [id] was shown, for what the model is told of it. */
export function sinceJob(
  { turns }: Pick<Incoming, "turns">,
  id: string,
): {
  /** Whether 말랑이 has shown and said nothing since, so its next reply is the first to them. */
  readonly fresh: boolean;
  /** How many drafts were shown since. */
  readonly drafts: number;
  /** The last question asked since. */
  readonly asked: Choice | null;
} {
  const parts = turns.flatMap(({ role, parts }) =>
    parts.map((part) => ({ role, part }))
  );
  const at = parts.findLastIndex(({ part }) =>
    part.kind === "job" && part.id === id
  );
  const since = parts.slice(at + 1);
  const asked = since.findLast(({ part }) => part.kind === "asked")?.part;
  return {
    fresh: !since.some(({ role, part }) =>
      role === "assistant" || part.kind === "asked" || part.kind === "draft"
    ),
    drafts: since.filter(({ part }) => part.kind === "draft").length,
    asked: asked?.kind === "asked" ? asked.choice : null,
  };
}

/** Held against each card as it is made, for a card that names whose, where or when by a guess. */
const AS_READ =
  "Check each card against what was read before you propose it: a country, a person, what someone was or a date that the reading does not give for that very fact stays out of the question and the answer alike.";

/**
 * What the app adds after the user's latest words, once they answered the question about their
 * photos: that the cards to come are the sample, or, with the sample shown, what the rest is. As
 * rules of the prompt alone they were outweighed by a page full of facts. The user's own words, in
 * place of an option, may name a part they want whole, which only the model can tell.
 */
function stageOf(incoming: Incoming): string | null {
  const job = incoming.jobs.at(-1);
  if (job === undefined) return null;
  const { asked, drafts } = sinceJob(incoming, job);
  if (asked === null || drafts > 1) return null;
  if (drafts === 1) {
    return `The cards shown so far are a sample. If the user now wants to go on, the rest is every fact read of the photos that no card holds yet, from every section and table, the parts they did not pick first too, in one proposal. Leave out what the page itself crosses out or marks as not needed. Of what could not be read, say nothing again. ${AS_READ}`;
  }
  const said = incoming.turns.at(-1)?.parts.at(-1);
  const next = said?.kind === "said" && asked.options.includes(said.text.trim())
    ? "The user picked an option of your question, and has seen no card of these photos yet. Propose the sample now, asking nothing first: 3 to 5 cards in all, counted over every group, however much the option covers. The rest comes once the user has seen these."
    : "The user answered your question in their own words. Where these name what they want, a part, an amount or all of something, make exactly that, whole and at once, however many cards it takes; where they fill in what could not be read, it goes on a card now. Only where they name nothing, as a plain yes does, propose a sample of 3 to 5 cards in all.";
  return `${next} ${AS_READ}`;
}

/** The shape of an IANA name, Area/Location or UTC, which leaves out an offset such as +05:00. */
const TIME_ZONE = /^(?:UTC|[A-Za-z]+(?:\/[A-Za-z0-9_+-]+){1,2})$/;

const front = (card: Record<string, unknown>, ids: IdSource): string => {
  const read = readCard(card, ids);
  return typeof read === "string"
    ? "?"
    : [...read.front].slice(0, FRONT_SHOWN).join("");
};

/**
 * A draft as the model reads it, at three lengths, longest first: every card whole, every card's
 * front, and its cards counted. Cards are numbered through the draft, as `revise_cards` takes them.
 * One [added] to a note is told as it is there now, which its user may have changed since.
 */
function drafted(
  proposal: Proposal,
  added: Added | undefined,
  ids: IdSource,
): [string, string, string] {
  const count = proposal.groups.reduce((n, group) => n + group.cards.length, 0);
  const header = `Draft shown to the user, proposal ${proposal.id}: ${
    proposal.kind === "cards" ? "new cards" : "changes to cards"
  } for the ${
    proposal.deck.id === null ? "new " : ""
  }note "${proposal.deck.name}"`;
  const became = added === undefined
    ? proposal.deck.id === null
      ? " It is not added, so it has no deck_id: for more cards in that note, call propose_deck with the same name and only the new cards."
      : ""
    : ` The user has added it: ${added.cards.size} of its ${count} cards are in their note "${added.deck.name}" (deck_id ${added.deck.id}), given here with their card_id as they are there now. Change those with propose_changes. The others are not in the note; add cards to it with propose_cards.`;
  const listed = (line: (card: Record<string, unknown>) => string) => {
    let number = 0;
    return [
      `${header}.${became}`,
      ...proposal.groups.flatMap((group) => [
        `Group ${group.id} "${group.title}", ${group.format} cards:`,
        ...group.cards.map(({ id, card }) => {
          const { id: stored, ...now } = added?.cards.get(id) ?? {};
          return `${++number}. ${
            stored === undefined
              ? line(card)
              : `(card_id ${stored}) ${line(now)}`
          }`;
        }),
      ]),
    ].join("\n");
  };
  return [
    listed((card) => JSON.stringify(card)),
    listed((card) => front(card, ids)),
    `${header}, ${count} cards.${became}`,
  ];
}

/**
 * The turns as the model reads them. What the app knows and the user did not write, the drafts and
 * questions shown and what became of the photos, opens the user turn it belongs to as
 * `<app_notes>`: said in an assistant turn, a model takes it for its own words and writes more of
 * it. A draft shown again is described where it was last shown, and the drafts as they fit
 * `MAX_DESCRIBED`, the latest first. [jobs] says what was read by each photo job, and [refused] why
 * the unread photos are not being read, null when they were not asked for; [added] says what
 * the user has added of each draft. What stage the photos are at closes the last user turn.
 */
export function writeTurns(
  incoming: Incoming,
  jobs: ReadonlyMap<string, string>,
  refused: string | null,
  added: ReadonlyMap<string, Added>,
  ids: IdSource,
): Turn[] {
  const drafts = new Map<Part, string>();
  const described = new Set<string>();
  let left = MAX_DESCRIBED;
  for (const part of incoming.turns.flatMap((turn) => turn.parts).reverse()) {
    if (part.kind !== "draft") continue;
    const { id } = part.proposal;
    if (described.has(id)) {
      drafts.set(
        part,
        `Proposal ${id} as it was then; a later version follows.`,
      );
      continue;
    }
    described.add(id);
    const lengths = drafted(part.proposal, added.get(id), ids);
    const text = lengths.find((one) => [...one].length <= left) ?? lengths[2];
    left = Math.max(0, left - [...text].length);
    drafts.set(part, text);
  }
  const note = (part: Exclude<Part, { kind: "said" }>): string => {
    switch (part.kind) {
      case "draft":
        return drafts.get(part) ?? "";
      case "asked":
        return `Question shown to the user: ${part.choice.prompt} (${
          part.choice.options.join(" / ")
        })`;
      case "job":
        return jobs.get(part.id) ??
          `Photo job ${part.id} read ${part.photos} photos earlier; read_photo_job reads them again.`;
      case "attached":
        return part.photos === incoming.unread?.photos && refused !== null
          ? `The user attached ${part.photos.length} photos. ${refused}`
          : `The user attached ${part.photos.length} photos.`;
    }
  };
  const stage = stageOf(incoming);
  return incoming.turns.map(({ role, parts }, index) => {
    const pieces: string[] = [];
    let notes: string[] = [];
    for (const part of parts) {
      if (part.kind !== "said") {
        notes.push(note(part));
        continue;
      }
      if (notes.length > 0) pieces.push(wrap(notes));
      notes = [];
      if (part.text.trim() !== "") pieces.push(part.text);
    }
    if (stage !== null && index === incoming.turns.length - 1) {
      notes.push(stage);
    }
    if (notes.length > 0) pieces.push(wrap(notes));
    return { role, text: pieces.join("\n\n") };
  });
}

const wrap = (notes: readonly string[]) =>
  `<app_notes>\n${notes.join("\n\n")}\n</app_notes>`;

/**
 * [text] within `MAX_TURN_TEXT` characters: whole when it fits, and otherwise its head and tail
 * around a marker counting the characters left out.
 */
function shorten(text: string): string {
  const chars = [...text];
  if (chars.length <= MAX_TURN_TEXT) return text;
  const marker = (left: number) => `\n\n[… ${left} characters left out …]\n\n`;
  // The marker for the whole text is the longest any omission needs.
  const kept = MAX_TURN_TEXT - [...marker(chars.length)].length;
  const head = Math.ceil(kept / 2);
  const tail = kept - head;
  return chars.slice(0, head).join("") + marker(chars.length - kept) +
    chars.slice(chars.length - tail).join("");
}

/** [body] with each assistant turn's text shortened, its other parts as they were. */
export function shortenReplies(body: unknown): unknown {
  if (!isRecord(body) || !Array.isArray(body.messages)) return body;
  return {
    ...body,
    messages: body.messages.map((message: unknown) =>
      isRecord(message) && message.role === "assistant" &&
        typeof message.text === "string"
        ? { ...message, text: shorten(message.text) }
        : message
    ),
  };
}

/** The turns, what they hold and the open note, or null when the body is not such a request. */
export function readMessage(body: unknown): Incoming | null {
  if (!isRecord(body) || !Array.isArray(body.messages)) return null;
  const messages = body.messages;
  if (messages.length === 0 || messages.length > MAX_TURNS) return null;
  const turns: { role: "user" | "assistant"; parts: Part[] }[] = [];
  const proposals = new Map<string, Proposal>();
  const jobs: string[] = [];
  let unread: Pick<Unread, "photos" | "text"> | null = null;
  // Whether 말랑이 has said anything since the unread photos were attached.
  let answered = false;
  // What the assistant turns since the last user turn showed.
  let shown: Part[] = [];
  for (const message of messages) {
    if (!isRecord(message)) return null;
    const text = typeof message.text === "string" ? message.text : null;
    // An assistant turn's text is already shortened (`shortenReplies`); a user's longer is refused.
    if (text === null || [...text].length > MAX_TURN_TEXT) return null;
    const said: Part = { kind: "said", text };
    if (message.role === "assistant") {
      if (message.photos !== undefined) return null;
      const parts = readShown(message);
      if (parts === null) return null;
      for (const part of parts) {
        if (part.kind === "draft") {
          proposals.set(part.proposal.id, part.proposal);
        } else if (part.kind === "job") {
          jobs.push(part.id);
          unread = null;
        }
      }
      shown.push(...parts);
      // A turn that said nothing, as one does when its user left or its model failed before any
      // text, is no turn: clients send it back. Nor is one before any user turn, as a window of
      // the last 40 can start with: Anthropic requires a history that starts with a user's.
      if (text.trim() !== "" && turns.length > 0) {
        turns.push({ role: "assistant", parts: [said] });
        answered = true;
      }
      continue;
    }
    if (
      message.role !== "user" || message.proposals !== undefined ||
      message.choice !== undefined || message.job !== undefined
    ) return null;
    const parts = shown;
    shown = [];
    if (message.photos !== undefined) {
      const photos = readPhotos(message.photos);
      if (photos === null) return null;
      unread = { photos, text };
      answered = false;
      parts.push({ kind: "attached", photos });
    } else if (text.trim() === "") return null;
    parts.push(said);
    // The turns left out between two user turns leave them adjacent; the providers take alternation.
    const last = turns.at(-1);
    if (last?.role === "user") last.parts.push(...parts);
    else turns.push({ role: "user", parts });
  }
  if (turns.length === 0 || shown.length > 0) return null;
  if (turns.at(-1)?.role !== "user") return null;
  const context = body.context;
  let deckId: string | null = null;
  let timeZone: string | null = null;
  if (context !== undefined) {
    if (!isRecord(context)) return null;
    if (context.deck_id !== undefined) {
      const id = typeof context.deck_id === "string"
        ? context.deck_id.toLowerCase()
        : null;
      if (id === null || !UUID.test(id)) return null;
      deckId = id;
    }
    if (context.time_zone !== undefined) {
      const zone = readTimeZone(context.time_zone);
      if (zone === "refused") return null;
      timeZone = zone;
    }
  }
  return {
    turns,
    proposals: [...proposals.values()],
    jobs,
    unread: unread === null ? null : { ...unread, answered },
    deckId,
    timeZone,
  };
}

/**
 * An IANA zone name as the runtime spells it; null when `Intl` does not know the name, which is
 * read as no zone; `"refused"` for what is no IANA name at all: not a string, or an offset or an
 * abbreviation.
 */
function readTimeZone(value: unknown): string | null | "refused" {
  if (typeof value !== "string" || !TIME_ZONE.test(value)) return "refused";
  try {
    return new Intl.DateTimeFormat(undefined, { timeZone: value })
      .resolvedOptions().timeZone;
  } catch (error) {
    if (error instanceof RangeError) return null;
    throw error;
  }
}

/** What an assistant turn showed, in the order the model is told of it, or null when it is malformed. */
function readShown(message: Record<string, unknown>): Part[] | null {
  const parts: Part[] = [];
  for (
    const value of Array.isArray(message.proposals) ? message.proposals : []
  ) {
    const proposal = parseProposal(value);
    if (proposal === null) return null;
    parts.push({ kind: "draft", proposal });
  }
  if (message.choice !== undefined) {
    const choice = isRecord(message.choice)
      ? parseChoice(message.choice)
      : null;
    if (choice === null) return null;
    parts.push({ kind: "asked", choice });
  }
  if (message.job !== undefined) {
    const job = readJobShown(message.job);
    if (job === null) return null;
    parts.push({ kind: "job", ...job });
  }
  return parts;
}

/** A user turn's photo ids: 1 to `MAX_JOB_PHOTOS` distinct uuids, or null. */
function readPhotos(value: unknown): readonly string[] | null {
  if (
    !Array.isArray(value) || value.length === 0 ||
    value.length > MAX_JOB_PHOTOS
  ) return null;
  const ids: string[] = [];
  for (const id of value) {
    const read = typeof id === "string" ? id.toLowerCase() : "";
    if (!UUID.test(read) || ids.includes(read)) return null;
    ids.push(read);
  }
  return ids;
}

/** An assistant turn's job, as the `job` event sent it, or null when it is not one. */
function readJobShown(value: unknown): { id: string; photos: number } | null {
  if (!isRecord(value) || typeof value.id !== "string") return null;
  const id = value.id.toLowerCase();
  const photos = value.photos;
  if (
    !UUID.test(id) || typeof photos !== "number" ||
    !Number.isSafeInteger(photos) || photos < 1 || photos > MAX_JOB_PHOTOS
  ) return null;
  return { id, photos };
}
