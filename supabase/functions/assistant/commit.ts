/**
 * Applies a proposal the user confirmed (ADR 0190): the cards checked in each group, through the
 * shared write path, `create_deck` and `add_cards` or `update_cards`, with their refusals.
 */

import { SupabaseError } from "../_shared/auth.ts";
import {
  type Deck,
  listDecks,
  type Store,
  takenCardIds,
} from "../_shared/store.ts";
import { callTool, type ToolDeps } from "../_shared/tools.ts";
import {
  type Answer,
  type Caller,
  isRecord,
  MAX_BODY_BYTES,
  readBody,
  refusal,
  refuseSuspended,
  storeOf,
} from "./answer.ts";
import { parseProposal, type Proposal, type ProposedCard } from "./tools.ts";

/** A commit's answer: what the write tool answered, or why nothing was written. */
export type Committed =
  | {
    readonly kind: "written";
    readonly deck: { readonly id: string; readonly name: string };
    readonly result: Record<string, unknown>;
  }
  | { readonly kind: "bad_request"; readonly message: string }
  | {
    readonly kind: "refused";
    readonly message: string;
    /** A note this commit made and could not delete, with the delete tool's reason. */
    readonly left?: { readonly deckId: string; readonly reason: string };
  };

/**
 * The cards of [proposal] whose ids [checked] names under their group, or why the selection is not
 * one: a group the proposal lacks, a card its group lacks, or nothing checked.
 */
function selection(
  proposal: Proposal,
  checked: unknown,
): ProposedCard[] | string {
  if (
    typeof checked !== "object" || checked === null || Array.isArray(checked)
  ) {
    return "checked must map each group's id to the ids of its cards to add.";
  }
  const chosen: ProposedCard[] = [];
  for (const [groupId, ids] of Object.entries(checked)) {
    const group = proposal.groups.find((one) => one.id === groupId);
    if (group === undefined) return `the proposal has no group ${groupId}.`;
    if (!Array.isArray(ids)) {
      return `checked.${groupId} must be a list of card ids.`;
    }
    for (const id of new Set(ids)) {
      const card = group.cards.find((one) => one.id === id);
      if (card === undefined) {
        return `group ${groupId} has no card ${String(id)}.`;
      }
      chosen.push(card);
    }
  }
  return chosen.length === 0 ? "no card is checked." : chosen;
}

/**
 * The live note of [proposal]'s name made since it was proposed, or null. The chat goes on with a new
 * note's draft in another of the same name, so the first of them added makes the note of both.
 */
async function noteMadeSince(
  proposal: Proposal,
  store: Store,
): Promise<Deck | null> {
  // Both ids are version 7 uuids made here, which sort by the time they were made.
  const made = (await listDecks(store)).find(({ id, name }) =>
    name === proposal.deck.name && id > proposal.id
  );
  return made === undefined ? null : { id: made.id, name: made.name };
}

/** Writes the checked cards of [proposal] for the caller behind [store]. */
export async function commit(
  proposal: Proposal,
  checked: unknown,
  store: Store,
  deps: ToolDeps,
): Promise<Committed> {
  const chosen = selection(proposal, checked);
  if (typeof chosen === "string") {
    return { kind: "bad_request", message: chosen };
  }
  const cards = chosen.map(({ card }) => card);
  const deckId = proposal.deck.id;
  if (proposal.kind === "changes") {
    if (deckId === null) {
      return { kind: "bad_request", message: "changes name their note." };
    }
    const changed = await callTool("update_cards", { cards }, store, deps);
    if (changed.kind === "refused") {
      return { kind: "refused", message: changed.message };
    }
    return wrote(changed.value, "updated")
      ? {
        kind: "written",
        deck: { id: deckId, name: proposal.deck.name },
        result: changed.value,
      }
      : { kind: "refused", message: reasons(changed.value) };
  }
  // A card keeps its draft's id, by which a later message finds it (`added.ts`). An id taken, by a
  // card added before or one deleted since, is not given again.
  const taken = await takenCardIds(store, chosen.map(({ id }) => id));
  const cardIds = chosen.map(({ id }) => taken.has(id) ? null : id);
  let deck = deckId === null
    ? await noteMadeSince(proposal, store)
    : { id: deckId, name: proposal.deck.name };
  const making = deck === null;
  if (deck === null) {
    const created = await callTool(
      "create_deck",
      { name: proposal.deck.name },
      store,
      deps,
    );
    if (created.kind === "refused") {
      return { kind: "refused", message: created.message };
    }
    const made: unknown = created.value.deck;
    if (
      typeof made !== "object" || made === null || !("id" in made) ||
      !("name" in made) ||
      typeof made.id !== "string" || typeof made.name !== "string"
    ) throw new Error("create_deck answered no deck");
    deck = { id: made.id, name: made.name };
  }
  const added = await callTool(
    "add_cards",
    { deck_id: deck.id, cards },
    store,
    { ...deps, cardIds },
  );
  if (added.kind === "result" && wrote(added.value, "added")) {
    return { kind: "written", deck, result: added.value };
  }
  const message = added.kind === "refused"
    ? added.message
    : reasons(added.value);
  // A note this commit made is not left empty, so a retry makes no second one.
  if (making) {
    const deleted = await callTool(
      "delete_deck",
      { deck_id: deck.id },
      store,
      deps,
    );
    if (deleted.kind === "refused") {
      return {
        kind: "refused",
        message,
        left: { deckId: deck.id, reason: deleted.message },
      };
    }
  }
  return { kind: "refused", message };
}

/** Whether [answer], a write tool's answer, wrote a card: its [key] list is not empty. */
function wrote(answer: Record<string, unknown>, key: string): boolean {
  const list = answer[key];
  return Array.isArray(list) && list.length > 0;
}

/** Why [answer] wrote no card, each card's reason by its index; one skipped or refused is not written. */
function reasons(answer: Record<string, unknown>): string {
  const list = (key: string): Record<string, unknown>[] =>
    Array.isArray(answer[key]) ? answer[key] : [];
  const each = [...list("skipped"), ...list("refused")]
    .sort((a, b) => Number(a.index) - Number(b.index))
    .map((one) => `Card ${String(one.index)}: ${String(one.reason)}`);
  return `No card was written. ${each.join(" ")}`;
}

/** `POST /assistant/commit`: the proposal and the cards checked, written as the caller. */
export async function commitRequest(caller: Caller): Promise<Answer> {
  const read = await readBody(caller.request, MAX_BODY_BYTES, caller.entry);
  if ("answer" in read) return read.answer;
  const suspended = await refuseSuspended(caller);
  if (suspended !== null) return suspended;
  const { body } = read;
  const entry = caller.entry;
  const proposal = isRecord(body) ? parseProposal(body.proposal) : null;
  if (proposal === null || !isRecord(body)) {
    return refusal(400, "bad_request", entry);
  }
  let committed;
  try {
    committed = await commit(
      proposal,
      body.checked,
      storeOf(caller),
      caller.deps,
    );
  } catch (error) {
    if (error instanceof SupabaseError) {
      return refusal(503, "unavailable", entry);
    }
    throw error;
  }
  switch (committed.kind) {
    case "bad_request":
      return refusal(400, "bad_request", entry, { message: committed.message });
    case "refused":
      return refusal(
        422,
        "refused",
        committed.left === undefined ? entry : {
          ...entry,
          left_deck_id: committed.left.deckId,
          left_reason: committed.left.reason,
        },
        { message: committed.message },
      );
    case "written":
      return {
        response: Response.json({ deck: committed.deck, ...committed.result }),
        entry: { ...entry, outcome: "committed" },
      };
  }
}
