/** The eval's conversations: what the learner says and holds, and what a right answer is. */

/** A stored card, plain or in blocks, as `add_cards` takes it; `missed` is its wrong answers. */
export type SeedCard = Record<string, unknown> & { readonly missed?: number };

export type Step = {
  readonly say: string;
  /** Photos attached, their paths relative to the file that holds the case. */
  readonly photos?: readonly string[];
  /** Adds the last proposal before this message, as the learner tapping 추가 does. */
  readonly addFirst?: boolean;
};

/** A fact a card must hold: every term in one card, each term its spellings parted by `|`. */
export type Fact = readonly string[];

export type Expect = {
  /** Whether 말랑이 asks before it proposes, in its first answer. */
  readonly ask: "must" | "never" | "may";
  /** What a question must be about, a pattern over the question, its options and the reply. */
  readonly askAbout?: string;
  readonly facts?: readonly Fact[];
  /** The share of `facts` the cards must hold, 1 when absent. */
  readonly factsMin?: number;
  /** Terms no card may hold. */
  readonly avoid?: readonly string[];
  /** Terms and what each is of: a card that holds one with a rival of its own and not with it is wrong. */
  readonly belongs?: readonly {
    readonly term: string;
    readonly to: string;
    readonly rivals: string;
  }[];
  /** The fewest and the most cards over the conversation, or none at all with [0, 0]. */
  readonly cards?: readonly [number, number];
  /** The most cards of the first proposal, where samples come first. */
  readonly samples?: number;
  /** The first words of the stored cards that must change, and no other. */
  readonly changes?: readonly string[];
  /** How many cards of the draft the last message may take away and add. */
  readonly draft?: { readonly removed: number; readonly added: number };
  /** What the notes hold once the last draft is added too: how many notes and cards, and these facts. */
  readonly stored?: {
    readonly decks: number;
    readonly cards: number;
    readonly facts: readonly Fact[];
  };
  /** The longest reply, in characters without a question's options, 120 when absent. */
  readonly chars?: number;
  /** A pattern every conversation's replies must hold, and one none may. */
  readonly says?: string;
  readonly saysNot?: string;
  /** The most web searches, 0 when absent. */
  readonly searches?: number;
  /** The note the new cards must be for, or null for one the user does not have yet. */
  readonly deck?: string | null;
  /** What a part of the photos that cannot be read is of: 말랑이 says so in one message, no more. */
  readonly unread?: string;
};

export type Case = {
  readonly id: string;
  readonly kind:
    | "simple"
    | "edit"
    | "ambiguous"
    | "clear-photo"
    | "hard-photo"
    | "off-topic";
  readonly title: string;
  /** Runs in the first round, which drops the candidates that fall short. */
  readonly screen?: boolean;
  /** Whether the prompt was changed to pass it, so its result says less; as `screen` when absent. */
  readonly tuned?: boolean;
  readonly decks?: readonly {
    readonly name: string;
    readonly cards: readonly SeedCard[];
  }[];
  readonly steps: readonly Step[];
  /** What the learner answers each question 말랑이 asks, in order: words, or an option's place. */
  readonly answers?: readonly (string | number)[];
  readonly expect: Expect;
};

const KINDS = [
  "simple",
  "edit",
  "ambiguous",
  "clear-photo",
  "hard-photo",
  "off-topic",
];

/** The cases of a cases file's [text]; one that is not of the form fails, naming it. */
export function parseCases(text: string): Case[] {
  const value: unknown = JSON.parse(text);
  if (!Array.isArray(value)) throw new Error("a cases file holds a list");
  const seen = new Set<string>();
  for (const one of value) {
    const named = String(one?.id);
    if (
      typeof one?.id !== "string" || seen.has(one.id) ||
      !KINDS.includes(one.kind) || typeof one.title !== "string" ||
      !Array.isArray(one.steps) || one.steps.length === 0 ||
      !one.steps.every((step: Step) => typeof step?.say === "string") ||
      !["must", "never", "may"].includes(one.expect?.ask)
    ) {
      throw new Error(
        `the case ${named} is not of the form, or is there twice`,
      );
    }
    seen.add(one.id);
  }
  return value;
}
