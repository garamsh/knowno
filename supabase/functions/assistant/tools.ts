/**
 * The assistant's tools (ADR 0190, ADR 0197, ADR 0198): the MCP read tools, called as `mcp` calls
 * them; a card form's guide; the proposal tools, which validate as `add_cards` and `update_cards`
 * do, hold each group to one form and write nothing; a draft's cards changed one by one or a group
 * at a time; a question with choices; the photo job tools; and the study record. A proposal is shown to the user, who adds it.
 */

import {
  type Form,
  formOf,
  FORMS,
  type Skills,
} from "../_shared/card_forms.ts";
import { type IdSource, uuidV7 } from "../_shared/cards.ts";
import { keptOf, readCard } from "../_shared/input.ts";
import { deckKeys, readCards, readDeck, type Store } from "../_shared/store.ts";
import { callTool, MAX_CARDS, type ToolDeps, TOOLS } from "../_shared/tools.ts";
import type { Added } from "./added.ts";
import {
  cancelPhotoJob,
  type PhotoContext,
  readPhotoJob,
} from "./photo_tools.ts";
import type { ToolSpec } from "./providers.ts";
import { MAX_PERIOD_DAYS, readStudyRecord } from "./study_record.ts";

/** A card of a proposal: its id, and the card as `add_cards` or `update_cards` takes it. */
export type ProposedCard = {
  readonly id: string;
  readonly card: Record<string, unknown>;
};

export type Group = {
  readonly id: string;
  readonly title: string;
  /** The form every card of the group takes. */
  readonly format: Form;
  readonly cards: readonly ProposedCard[];
};

/**
 * A draft the user adds or not: new cards for a deck, a new deck when its id is null, or changes
 * to existing cards, whose card ids are theirs. Nothing in it is saved.
 */
export type Proposal = {
  readonly id: string;
  readonly kind: "cards" | "changes";
  readonly deck: { readonly id: string | null; readonly name: string };
  readonly groups: readonly Group[];
};

/** A question the user answers by picking one option or typing; the turn ends with it. */
export type Choice = {
  readonly prompt: string;
  readonly options: readonly string[];
};

/** What a tool shows the user beside its answer to the model. */
export type Shown =
  | { readonly kind: "proposal"; readonly proposal: Proposal }
  /** The draft held back, every card of which repeats an earlier one: nothing is shown. */
  | { readonly kind: "dropped"; readonly id: string }
  /** A question, and the sentence on what could not be read that is said before it. */
  | {
    readonly kind: "choice";
    readonly choice: Choice;
    readonly unread: string | null;
  };

/** A tool's answer to the model, and what it shows the user, if anything. */
export type Ran = {
  readonly content: Record<string, unknown> | string;
  readonly isError: boolean;
  readonly shown: Shown | null;
};

const READ_TOOLS = ["list_decks", "list_cards", "search_cards"] as const;
const MAX_GROUPS = 20;
const MAX_TITLE = 60;
const MAX_NAME = 500;
const MAX_OPTIONS = 6;
const MAX_OPTION = 40;
const MAX_PROMPT = 200;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

const definition = (name: string) => {
  const tool = TOOLS.find((known) => known.name === name);
  if (tool === undefined) throw new Error(`no shared tool named ${name}`);
  return tool;
};

/** The form of a card as add_cards takes it, written out once, in propose_deck. */
function writtenCard() {
  const properties = definition("add_cards").inputSchema.properties;
  if (!("cards" in properties)) throw new Error("add_cards takes no cards");
  return properties.cards.items;
}

// The form is long and every call sends it, so the other tools name propose_deck's in its place.
// Each card is read against it all the same, and one that is not of it is refused with a reason.
const likewiseCard = {
  type: "object",
  description: "A card in the form propose_deck's cards take.",
};
const changedCard = {
  type: "object",
  description:
    "The card's id and its new blocks, in the form propose_deck's cards take; a block to keep is sent as list_cards returned it.",
  properties: {
    id: { type: "string", format: "uuid" },
    // Named apart from its form, or a model sends the id alone.
    blocks: { type: "array", minItems: 1, items: { type: "object" } },
  },
  required: ["id", "blocks"],
};

const groupsField = (card: unknown) => ({
  type: "array",
  minItems: 1,
  maxItems: MAX_GROUPS,
  description:
    `The cards by area or topic, ${MAX_CARDS} cards at most over all groups. Every card of a group takes the group's form; cards of another form go in a group of their own.`,
  items: {
    type: "object",
    properties: {
      title: {
        type: "string",
        minLength: 1,
        maxLength: MAX_TITLE,
        description:
          "The area or topic, as the user will see it, such as 1단원 or 동사.",
      },
      format: {
        type: "string",
        enum: FORMS,
        description:
          "The card form every card of the group takes, as the card forms index names it.",
      },
      cards: { type: "array", minItems: 1, maxItems: MAX_CARDS, items: card },
    },
    required: ["title", "format", "cards"],
    additionalProperties: false,
  },
});

const deckIdField = {
  type: "string",
  format: "uuid",
  description: "The note's id, as list_decks returned it.",
};

/** The tools the model is offered, the shared read tools first. */
export const ASSISTANT_TOOLS: readonly ToolSpec[] = [
  ...READ_TOOLS.map((name) => {
    const tool = definition(name);
    return {
      name,
      description: tool.description,
      inputSchema: tool.inputSchema,
    };
  }),
  {
    name: "read_card_form",
    description:
      "Reads one card form's guide: its rules, a good and a bad example, and its edge cases.",
    inputSchema: {
      type: "object",
      properties: { form: { type: "string", enum: FORMS } },
      required: ["form"],
      additionalProperties: false,
    },
  },
  {
    name: "read_study_record",
    description:
      "Reads the user's study record: each note's cards by progress (new, learning, mastered), its cards due, and its answers and the share answered Know in the period, and the cards answered Don't know most often in it, at most 50, with their blocks as list_cards returns them, so they can be gathered into a note or a table.",
    inputSchema: {
      type: "object",
      properties: {
        deck_id: {
          type: "string",
          format: "uuid",
          description:
            "Only this note, as list_decks returned its id; every note when left out.",
        },
        period_days: {
          type: "integer",
          minimum: 1,
          maximum: MAX_PERIOD_DAYS,
          description: "How many days back the answers count, 30 by default.",
        },
      },
      additionalProperties: false,
    },
  },
  {
    name: "propose_deck",
    description:
      `Shows the user a new note (deck) with its cards as a draft. Nothing is saved: the user adds the cards they check. Cards take add_cards' forms.`,
    inputSchema: {
      type: "object",
      properties: {
        name: {
          type: "string",
          minLength: 1,
          maxLength: MAX_NAME,
          description: "The note's name.",
        },
        groups: groupsField(writtenCard()),
      },
      required: ["name", "groups"],
      additionalProperties: false,
    },
  },
  {
    name: "propose_cards",
    description:
      `Shows the user new cards for one of their notes as a draft. Nothing is saved: the user adds the cards they check. Cards take the forms propose_deck's do; a card matching one in the note is left out as a duplicate.`,
    inputSchema: {
      type: "object",
      properties: { deck_id: deckIdField, groups: groupsField(likewiseCard) },
      required: ["deck_id", "groups"],
      additionalProperties: false,
    },
  },
  {
    name: "propose_changes",
    description:
      `Shows the user changes to cards of one of their notes as a draft. Nothing is saved: the user applies the changes they check. Each card is its id with its new blocks; read the cards first.`,
    inputSchema: {
      type: "object",
      properties: { deck_id: deckIdField, groups: groupsField(changedCard) },
      required: ["deck_id", "groups"],
      additionalProperties: false,
    },
  },
  {
    name: "regenerate_group",
    description:
      "Remakes one whole group of a draft shown earlier in this conversation in the given format, keeping the draft's other groups as they are. Give the proposal's and the group's ids as the app's notes name them.",
    inputSchema: {
      type: "object",
      properties: {
        proposal_id: { type: "string", format: "uuid" },
        group_id: { type: "string", format: "uuid" },
        format: { type: "string", enum: FORMS },
        cards: {
          type: "array",
          minItems: 1,
          maxItems: MAX_CARDS,
          items: likewiseCard,
        },
      },
      required: ["proposal_id", "group_id", "format", "cards"],
      additionalProperties: false,
    },
  },
  {
    name: "revise_cards",
    description:
      "Changes or takes out single cards of a draft shown earlier in this conversation, and shows the draft again with every other card as it was. Use it whenever the user asks to change some cards of a draft: never propose the draft again for that. A changed card keeps its group's form; regenerate_group changes a group's form.",
    inputSchema: {
      type: "object",
      properties: {
        proposal_id: { type: "string", format: "uuid" },
        cards: {
          type: "array",
          maxItems: MAX_CARDS,
          description: "The cards to change, each whole as it should now be.",
          items: {
            type: "object",
            properties: {
              number: {
                type: "integer",
                minimum: 1,
                description:
                  "The card's number in the app's note of the draft.",
              },
              card: likewiseCard,
            },
            required: ["number", "card"],
            additionalProperties: false,
          },
        },
        remove: {
          type: "array",
          maxItems: MAX_CARDS,
          description: "The numbers of the cards to take out.",
          items: { type: "integer", minimum: 1 },
        },
      },
      required: ["proposal_id"],
      additionalProperties: false,
    },
  },
  {
    name: "ask_choice",
    description:
      `Asks the user one question with ${MAX_OPTIONS} or fewer short options to tap, such as the format, the area or the amount, before generating. The turn ends here; the user's pick, or a typed answer, comes as their next message.`,
    inputSchema: {
      type: "object",
      properties: {
        prompt: { type: "string", minLength: 1, maxLength: MAX_PROMPT },
        options: {
          type: "array",
          minItems: 2,
          maxItems: MAX_OPTIONS,
          items: { type: "string", minLength: 1, maxLength: MAX_OPTION },
        },
        unread: {
          type: "string",
          maxLength: MAX_PROMPT,
          description:
            "Only where the app's note names places of the photos that could not be read for sure: one short sentence, shown to the user before the question, that says where the one or two with the most to learn are and what they are about, and that the user can type them for you to add. Leave out answer keys and places whose words are clear. Say nothing of it in prompt.",
        },
      },
      required: ["prompt", "options"],
      additionalProperties: false,
    },
  },
  {
    name: "read_photo_job",
    description:
      "Reads a photo job's progress and what was read of its photos, in order, a page at a time: call again with from set to next_from for the rest.",
    inputSchema: {
      type: "object",
      properties: {
        job_id: { type: "string", format: "uuid" },
        from: {
          type: "integer",
          minimum: 1,
          description: "The position of the first photo to read, 1 by default.",
        },
      },
      required: ["job_id"],
      additionalProperties: false,
    },
  },
  {
    name: "cancel_photo_job",
    description:
      "Cancels a running photo job when the user asks: its photos not yet read are not read, and what was read stays.",
    inputSchema: {
      type: "object",
      properties: { job_id: { type: "string", format: "uuid" } },
      required: ["job_id"],
      additionalProperties: false,
    },
  },
];

/**
 * How the model asks for web search, offered in place of the provider's own search tool where the
 * configuration allows searches: a search tool always at hand was used on questions that are no
 * study, and the model that reads the request judges what no list of words can (ADR 0302).
 */
export const OPEN_SEARCH: ToolSpec = {
  name: "open_web_search",
  description:
    "Opens web search for the rest of this reply. Call it only when the user asked you to look study material up, or when the cards need something that changes, such as this year's exam rules. Not for what you know well, and never for a request that is not study.",
  inputSchema: {
    type: "object",
    properties: {
      reason: {
        type: "string",
        enum: ["user_asked", "must_be_recent"],
        description: "Why the reply needs a search.",
      },
    },
    required: ["reason"],
    additionalProperties: false,
  },
};

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

const idOf = (value: unknown): string | null =>
  typeof value === "string" && UUID.test(value.toLowerCase())
    ? value.toLowerCase()
    : null;

const trimmed = (value: unknown, max: number): string | null => {
  if (typeof value !== "string") return null;
  const text = value.trim();
  return text === "" || [...text].length > max ? null : text;
};

const refuse = (message: string): Ran => ({
  content: message,
  isError: true,
  shown: null,
});

/** A proposal as the client sent it back, or null when it is not one. */
export function parseProposal(value: unknown): Proposal | null {
  if (
    !isRecord(value) || !isRecord(value.deck) || !Array.isArray(value.groups)
  ) return null;
  const id = idOf(value.id);
  const kind = value.kind === "cards" || value.kind === "changes"
    ? value.kind
    : null;
  const deckId = value.deck.id === null ? null : idOf(value.deck.id);
  const name = trimmed(value.deck.name, MAX_NAME);
  if (
    id === null || kind === null || name === null ||
    (deckId === null && (value.deck.id !== null || kind === "changes")) ||
    value.groups.length === 0 || value.groups.length > MAX_GROUPS
  ) return null;
  const groups: Group[] = [];
  let total = 0;
  for (const group of value.groups) {
    if (!isRecord(group) || !Array.isArray(group.cards)) return null;
    const groupId = idOf(group.id);
    const title = trimmed(group.title, MAX_TITLE);
    const format = FORMS.find((known) => known === group.format);
    if (groupId === null || title === null || format === undefined) return null;
    const cards: ProposedCard[] = [];
    for (const proposed of group.cards) {
      const cardId = isRecord(proposed) ? idOf(proposed.id) : null;
      if (cardId === null || !isRecord(proposed) || !isRecord(proposed.card)) {
        return null;
      }
      cards.push({ id: cardId, card: proposed.card });
    }
    total += cards.length;
    groups.push({ id: groupId, title, format, cards });
  }
  if (total === 0 || total > MAX_CARDS) return null;
  return { id, kind, deck: { id: deckId, name }, groups };
}

type Skipped = { group: number; index: number; front: string; reason: string };
type Refused = { group: number; index: number; reason: string };
/** A card whose form is not its group's. */
type Misplaced = { group: number; index: number; form: Form };

/** A group as the model gave it. */
type GroupInput = { title: string; format: Form; cards: unknown[] };

/**
 * The refusal of a proposal whose groups mix forms, naming each card out of its group's form, or
 * null when every card takes its group's.
 */
function mixedForms(
  groups: readonly GroupInput[],
  misplaced: readonly Misplaced[],
): Ran | null {
  if (misplaced.length === 0) return null;
  const named = misplaced.map(({ group, index, form }) =>
    `card ${index} of group ${group} (${groups[group]?.title}, ${
      groups[group]?.format
    }) is a ${form} card`
  );
  return refuse(
    `Nothing was shown: a group holds cards of one form, and ${
      named.join("; ")
    }. Move each into a group of its form, one group a form, or rewrite it in its group's form; read_card_form says what each form holds.`,
  );
}

/**
 * Reads each group's cards as `add_cards` reads them, leaving out duplicates of [keys] and of the
 * cards before, and names each card out of its group's form; keeps the groups with a card left.
 * [ids] names the groups kept as before, by index.
 */
function readGroups(
  input: readonly GroupInput[],
  keys: Map<string, string>,
  deps: IdSource,
  groupIds: readonly (string | undefined)[],
): {
  groups: Group[];
  skipped: Skipped[];
  refused: Refused[];
  misplaced: Misplaced[];
} {
  const groups: Group[] = [];
  const skipped: Skipped[] = [];
  const refused: Refused[] = [];
  const misplaced: Misplaced[] = [];
  for (const [g, group] of input.entries()) {
    const cards: ProposedCard[] = [];
    for (const [index, value] of group.cards.entries()) {
      const card = readCard(value, deps);
      if (typeof card === "string" || !isRecord(value)) {
        refused.push({
          group: g,
          index,
          reason: `groups[${g}].cards[${index}]: ${
            typeof card === "string" ? card : "the card must be an object."
          }`,
        });
        continue;
      }
      const form = formOf(card.blocks.map((block) => block.type));
      if (form !== group.format) {
        misplaced.push({ group: g, index, form });
        continue;
      }
      if (keys.has(card.key)) {
        skipped.push({
          group: g,
          index,
          front: card.front,
          reason:
            "a card with the same first-shown text is already in the note or this proposal",
        });
        continue;
      }
      const id = uuidV7(deps);
      keys.set(card.key, id);
      cards.push({ id, card: value });
    }
    if (cards.length > 0) {
      groups.push({
        id: groupIds[g] ?? uuidV7(deps),
        title: group.title,
        format: group.format,
        cards,
      });
    }
  }
  return { groups, skipped, refused, misplaced };
}

/** The groups argument read, or a refusal naming what is wrong. */
function groupsOf(value: unknown): GroupInput[] | string {
  const form =
    `Send groups as a list of {"title":"1단원","format":"text","cards":[...]}: a title of 1 to ${MAX_TITLE} characters, a format of ${
      FORMS.join(", ")
    } and at least one card.`;
  if (typeof value === "string") {
    return `groups is text, and must be a list, not a JSON string. ${form}`;
  }
  if (
    !Array.isArray(value) || value.length === 0 || value.length > MAX_GROUPS
  ) {
    return `groups must be a list of 1 to ${MAX_GROUPS} groups. ${form}`;
  }
  const groups = [];
  let total = 0;
  for (const [index, group] of value.entries()) {
    const at = `groups[${index}]`;
    if (!isRecord(group)) return `${at} must be an object. ${form}`;
    const title = trimmed(group.title, MAX_TITLE);
    if (title === null) {
      return `${at}.title must be text of 1 to ${MAX_TITLE} characters. ${form}`;
    }
    const format = FORMS.find((known) => known === group.format);
    if (format === undefined) {
      return `${at}.format must be one of ${
        FORMS.join(", ")
      }, and a table card's group is table. ${form}`;
    }
    if (!Array.isArray(group.cards) || group.cards.length === 0) {
      return `${at}.cards must be a list of at least one card, each {"blocks":[...]}. ${form}`;
    }
    total += group.cards.length;
    groups.push({ title, format, cards: group.cards });
  }
  if (total > MAX_CARDS) {
    return `A proposal holds at most ${MAX_CARDS} cards, and this one has ${total}. Nothing was shown. Propose ${MAX_CARDS} or fewer now and the rest in a later turn.`;
  }
  return groups;
}

/** The model's view of a proposal it made: its ids and each group's size. */
function summary(proposal: Proposal, skipped: Skipped[], refused: Refused[]) {
  return {
    proposal_id: proposal.id,
    deck: proposal.deck,
    groups: proposal.groups.map((group) => ({
      group_id: group.id,
      title: group.title,
      format: group.format,
      cards: group.cards.length,
    })),
    skipped,
    refused,
    shown_to_user:
      "Nothing is saved until the user taps 추가 and checks the cards to keep.",
  };
}

function shownProposal(
  proposal: Proposal,
  skipped: Skipped[],
  refused: Refused[],
): Ran {
  if (proposal.groups.length === 0) {
    return refuse(
      `No card could be shown; nothing was proposed. ${
        JSON.stringify({ skipped, refused })
      } Fix the refused cards and propose again.`,
    );
  }
  return {
    content: {
      ...summary(proposal, skipped, refused),
      ...(refused.length === 0 ? {} : {
        next:
          "The refused cards were not shown, and the user knows nothing of them. Propose them put right now, in a proposal of their own, and say nothing of it in your reply.",
      }),
    },
    isError: false,
    shown: { kind: "proposal", proposal },
  };
}

const NOT_FOUND =
  "No note of the signed-in user has that deck_id, or it was deleted. Call list_decks for the ids of the user's notes.";

async function proposeCards(
  args: Record<string, unknown>,
  store: Store,
  deps: IdSource,
): Promise<Ran> {
  const groups = groupsOf(args.groups);
  if (typeof groups === "string") return refuse(groups);
  let deck: Proposal["deck"];
  let keys: Map<string, string>;
  if ("deck_id" in args) {
    const id = idOf(args.deck_id);
    const found = id === null ? null : await readDeck(store, id);
    if (found === null) return refuse(NOT_FOUND);
    deck = found;
    keys = await deckKeys(store, found.id);
  } else {
    const name = trimmed(args.name, MAX_NAME);
    if (name === null) {
      return refuse(`name must be 1 to ${MAX_NAME} characters.`);
    }
    deck = { id: null, name };
    keys = new Map();
  }
  const read = readGroups(groups, keys, deps, []);
  const mixed = mixedForms(groups, read.misplaced);
  if (mixed !== null) return mixed;
  return shownProposal(
    { id: uuidV7(deps), kind: "cards", deck, groups: read.groups },
    read.skipped,
    read.refused,
  );
}

async function proposeChanges(
  args: Record<string, unknown>,
  store: Store,
  deps: IdSource,
): Promise<Ran> {
  const id = idOf(args.deck_id);
  const deck = id === null ? null : await readDeck(store, id);
  if (deck === null) return refuse(NOT_FOUND);
  const input = groupsOf(args.groups);
  if (typeof input === "string") return refuse(input);
  const wanted = input.flatMap((group) =>
    group.cards.map((value) => isRecord(value) ? idOf(value.id) : null)
  );
  const stored = new Map(
    (await readCards(store, [...new Set(wanted.filter((one) => one !== null))]))
      .filter((card) => card.deck_id === deck.id)
      .map((card) => [card.id, card]),
  );
  const groups: Group[] = [];
  const refused: Refused[] = [];
  const misplaced: Misplaced[] = [];
  const changed = new Set<string>();
  for (const [g, group] of input.entries()) {
    const cards: ProposedCard[] = [];
    for (const [index, value] of group.cards.entries()) {
      const cardId = isRecord(value) ? idOf(value.id) : null;
      const card = cardId === null ? undefined : stored.get(cardId);
      if (cardId === null || card === undefined) {
        refused.push({
          group: g,
          index,
          reason: "no live card of this note has that id.",
        });
        continue;
      }
      if (changed.has(cardId)) {
        refused.push({
          group: g,
          index,
          reason: "the card is changed earlier in this call.",
        });
        continue;
      }
      const read = readCard(value, deps, keptOf(card));
      if (typeof read === "string" || !isRecord(value)) {
        refused.push({
          group: g,
          index,
          reason: `groups[${g}].cards[${index}]: ${
            typeof read === "string" ? read : "the card must be an object."
          }`,
        });
        continue;
      }
      const form = formOf(read.blocks.map((block) => block.type));
      if (form !== group.format) {
        misplaced.push({ group: g, index, form });
        continue;
      }
      changed.add(cardId);
      cards.push({ id: cardId, card: value });
    }
    if (cards.length > 0) {
      groups.push({
        id: uuidV7(deps),
        title: group.title,
        format: group.format,
        cards,
      });
    }
  }
  const mixed = mixedForms(input, misplaced);
  if (mixed !== null) return mixed;
  return shownProposal(
    { id: uuidV7(deps), kind: "changes", deck, groups },
    [],
    refused,
  );
}

/** The proposals a conversation showed, each in its latest version, and those the user has added. */
export type Earlier = {
  readonly proposals: readonly Proposal[];
  readonly added: ReadonlyMap<string, Added>;
  /** The draft held back until the model says which of its cards repeat an earlier one's. */
  readonly held: string | null;
  /** Whether the user is still to be told of a part of their photos that could not be read. */
  readonly untold: boolean;
};

/**
 * The draft of [earlier] with [id], or why it cannot be remade: one added is in the user's note, and
 * shown again it would be added there a second time.
 */
function openDraft(id: unknown, earlier: Earlier): Proposal | Ran {
  const proposal = earlier.proposals.find((one) => one.id === idOf(id));
  if (proposal === undefined) {
    return refuse("No proposal of this conversation has that proposal_id.");
  }
  const added = earlier.added.get(proposal.id);
  return added === undefined ? proposal : refuse(
    `The user has added that draft to their note "${added.deck.name}" (deck_id ${added.deck.id}): change its cards there with propose_changes, by the card_id the app's note gives each.`,
  );
}

async function regenerateGroup(
  args: Record<string, unknown>,
  store: Store,
  deps: IdSource,
  earlier: Earlier,
): Promise<Ran> {
  const proposal = openDraft(args.proposal_id, earlier);
  if ("isError" in proposal) return proposal;
  const at = proposal.groups.findIndex((group) =>
    group.id === idOf(args.group_id)
  );
  const format = FORMS.find((known) => known === args.format);
  if (at === -1 || proposal.kind !== "cards") {
    return refuse(
      "That proposal has no group with that group_id whose cards are new.",
    );
  }
  if (format === undefined) {
    return refuse(`format must be one of ${FORMS.join(", ")}.`);
  }
  const kept = proposal.groups.filter((_, index) => index !== at);
  const cards = Array.isArray(args.cards) ? args.cards : [];
  const total = kept.reduce((sum, group) => sum + group.cards.length, 0) +
    cards.length;
  if (cards.length === 0 || total > MAX_CARDS) {
    return refuse(
      `cards must hold 1 card or more, and the proposal at most ${MAX_CARDS} over all its groups.`,
    );
  }
  // The other groups' cards and the note's stand as they are, so a new card may not repeat them.
  const keys = proposal.deck.id === null
    ? new Map()
    : await deckKeys(store, proposal.deck.id);
  for (const group of kept) {
    for (const { id, card } of group.cards) {
      const read = readCard(card, deps);
      if (typeof read !== "string") keys.set(read.key, id);
    }
  }
  const old = proposal.groups[at];
  if (old === undefined) {
    return refuse("That proposal has no group with that group_id.");
  }
  const remade = [{ title: old.title, format, cards }];
  const read = readGroups(remade, keys, deps, [old.id]);
  const mixed = mixedForms(remade, read.misplaced);
  if (mixed !== null) return mixed;
  const replaced = read.groups[0];
  if (replaced === undefined) {
    return shownProposal(
      { ...proposal, groups: [] },
      read.skipped,
      read.refused,
    );
  }
  return shownProposal(
    {
      ...proposal,
      groups: proposal.groups.map((group, index) =>
        index === at ? replaced : group
      ),
    },
    read.skipped,
    read.refused,
  );
}

/** Changes and takes out the cards of a draft by their numbers through it, all or none of them. */
async function reviseCards(
  args: Record<string, unknown>,
  store: Store,
  deps: IdSource,
  earlier: Earlier,
): Promise<Ran> {
  // While a draft is held back the model is asked which of its cards to take out, and answering, one
  // named an earlier draft: the numbers are the held one's all the same.
  const answers = earlier.held !== null && args.cards === undefined;
  const proposal = openDraft(
    answers ? earlier.held : args.proposal_id,
    earlier,
  );
  if ("isError" in proposal) return proposal;
  const cards = proposal.groups.flatMap((group) =>
    group.cards.map((proposed) => ({ ...proposed, format: group.format }))
  );
  const changed = new Map<number, Record<string, unknown> | "removed">();
  const given = args.cards ?? [];
  const removed = args.remove ?? [];
  const known = (number: unknown): number is number =>
    typeof number === "number" && cards[number - 1] !== undefined &&
    !changed.has(number);
  const form =
    `Send cards as a list of {"number":2,"card":{...}} and remove as a list of numbers, each a card of the draft from 1 to ${cards.length}, named once.`;
  if (!Array.isArray(given) || !Array.isArray(removed)) return refuse(form);
  for (const value of given) {
    if (
      !isRecord(value) || !known(value.number) || !isRecord(value.card)
    ) return refuse(form);
    changed.set(value.number, value.card);
  }
  for (const number of removed) {
    if (!known(number)) return refuse(form);
    changed.set(number, "removed");
  }
  if (changed.size === 0 && proposal.id !== earlier.held) return refuse(form);
  // The cards that stand and the note's, which a changed card may not repeat.
  const keys = proposal.kind === "changes" || proposal.deck.id === null
    ? new Map<string, string>()
    : await deckKeys(store, proposal.deck.id);
  const stored = new Map(
    proposal.kind === "changes"
      ? (await readCards(store, cards.map(({ id }) => id)))
        .map((card) => [card.id, card])
      : [],
  );
  if (proposal.kind === "cards") {
    for (const [index, { id, card }] of cards.entries()) {
      const read = changed.has(index + 1) ? "changed" : readCard(card, deps);
      if (typeof read !== "string") keys.set(read.key, id);
    }
  }
  const wrong: string[] = [];
  const remade = new Map<number, ProposedCard>();
  for (const [number, value] of changed) {
    const old = cards[number - 1];
    if (value === "removed" || old === undefined) continue;
    const kept = stored.get(old.id);
    if (proposal.kind === "changes" && kept === undefined) {
      wrong.push(`card ${number} is no longer in the note`);
      continue;
    }
    const card = proposal.kind === "changes" ? { ...value, id: old.id } : value;
    const read = readCard(card, deps, kept && keptOf(kept));
    if (typeof read === "string") {
      wrong.push(`card ${number}: ${read}`);
      continue;
    }
    const format = formOf(read.blocks.map((block) => block.type));
    if (format !== old.format) {
      wrong.push(
        `card ${number} is now a ${format} card in a group of ${old.format} cards; regenerate_group changes a group's form`,
      );
    } else if (proposal.kind === "cards" && keys.has(read.key)) {
      wrong.push(
        `card ${number} repeats the first-shown text of a card in the note or the draft`,
      );
    } else {
      const id = proposal.kind === "changes" ? old.id : uuidV7(deps);
      keys.set(read.key, id);
      remade.set(number, { id, card });
    }
  }
  if (wrong.length > 0) {
    return refuse(`Nothing was changed: ${wrong.join("; ")}.`);
  }
  let number = 0;
  const groups = proposal.groups.map((group) => ({
    ...group,
    cards: group.cards.flatMap((proposed) => {
      number++;
      return changed.has(number) ? remade.get(number) ?? [] : proposed;
    }),
  })).filter((group) => group.cards.length > 0);
  if (groups.length === 0 && proposal.id === earlier.held) {
    return {
      content:
        "Nothing is shown: every card of it is on a card already. Make cards of what is left, or tell the user everything is on their cards.",
      isError: false,
      shown: { kind: "dropped", id: proposal.id },
    };
  }
  if (groups.length === 0) {
    return refuse(
      "Nothing was changed: that takes every card out, and a draft holds at least one. Tell the user nothing of it is saved unless they add it.",
    );
  }
  return shownProposal({ ...proposal, groups }, [], []);
}

/** The question [value] holds, within ask_choice's limits, or null when it holds none. */
export function parseChoice(value: Record<string, unknown>): Choice | null {
  const prompt = trimmed(value.prompt, MAX_PROMPT);
  const given = Array.isArray(value.options) ? value.options : [];
  const options = given.flatMap((option) => trimmed(option, MAX_OPTION) ?? []);
  return prompt === null || options.length < 2 ||
      options.length > MAX_OPTIONS || options.length !== given.length
    ? null
    : { prompt, options };
}

function askChoice(args: Record<string, unknown>, untold: boolean): Ran {
  const choice = parseChoice(args);
  if (choice === null) {
    return refuse(
      `ask_choice takes a prompt of 1 to ${MAX_PROMPT} characters and 2 to ${MAX_OPTIONS} options of 1 to ${MAX_OPTION} characters.`,
    );
  }
  const unread = trimmed(args.unread, MAX_PROMPT);
  if (untold && unread === null) {
    return refuse(
      "Not shown yet: the user does not know what could not be read of their photos. Ask again with unread, as its description says, and the question as it was.",
    );
  }
  return {
    content: {
      shown_to_user:
        "The user picks an option or types an answer as their next message.",
    },
    isError: false,
    shown: { kind: "choice", choice, unread },
  };
}

/**
 * Runs the tool [name] for the caller behind [store]; [earlier] is what the conversation showed,
 * [skills] the card forms' guides served to the caller, [photos] what the photo tools need and
 * [timeZone] the user's zone, when the message named it.
 */
export async function runTool(
  name: string,
  args: unknown,
  store: Store,
  deps: ToolDeps,
  earlier: Earlier,
  skills: Skills,
  photos: PhotoContext,
  timeZone: string | null,
): Promise<Ran> {
  if (!isRecord(args)) return refuse("The arguments must be a JSON object.");
  switch (name) {
    case "read_card_form": {
      const form = FORMS.find((known) => known === args.form);
      return form === undefined
        ? refuse(`form must be one of ${FORMS.join(", ")}.`)
        : { content: skills[form].text, isError: false, shown: null };
    }
    case "list_decks":
    case "list_cards":
    case "search_cards": {
      const result = await callTool(name, args, store, deps);
      return result.kind === "refused"
        ? refuse(result.message)
        : { content: result.value, isError: false, shown: null };
    }
    case "read_study_record":
      return await readStudyRecord(args, store, timeZone);
    case "propose_deck":
      if ("deck_id" in args) {
        return refuse(
          "propose_deck takes a name; use propose_cards for a note the user has.",
        );
      }
      return await proposeCards(args, store, deps);
    case "propose_cards":
      if (!("deck_id" in args)) return refuse(NOT_FOUND);
      return await proposeCards(args, store, deps);
    case "propose_changes":
      return await proposeChanges(args, store, deps);
    case "regenerate_group":
      return await regenerateGroup(args, store, deps, earlier);
    case "revise_cards":
      return await reviseCards(args, store, deps, earlier);
    case "ask_choice":
      return askChoice(args, earlier.untold);
    case "read_photo_job":
      return await readPhotoJob(args, photos);
    case "cancel_photo_job":
      return await cancelPhotoJob(args, photos);
    default:
      return refuse(
        `There is no tool named ${name}. The tools are ${
          ASSISTANT_TOOLS.map((tool) => tool.name).join(", ")
        }.`,
      );
  }
}
