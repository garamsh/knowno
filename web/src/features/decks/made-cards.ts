import type { Block, CellsDraft } from "./authoring";
import { type Candidate, printedOf } from "./photo-candidates";
import type { RefineAsk, Refinement } from "./refinement";

/** One photo's cards in the list, in their order. */
export type MadeCards = { id: string; cards: Candidate[] };

/**
 * [lists] with [photo]'s [cards] as its own, but for those another photo gave already, which stand
 * under that photo and are both photos' cards from then on.
 */
export function withPhoto(lists: MadeCards[], photo: string, cards: Candidate[]): MadeCards[] {
  const others = lists.filter(({ id }) => id !== photo).flatMap((list) => list.cards);
  const held = new Set(others.map(({ printed }) => printed));
  const shared = new Set(cards.map(({ printed }) => printed).filter((key) => held.has(key)));
  return lists.map((list) => ({
    ...list,
    cards:
      list.id === photo
        ? cards.filter(({ printed }) => !shared.has(printed))
        : list.cards.map((card) =>
            shared.has(card.printed) && !card.alsoOn?.includes(photo)
              ? { ...card, alsoOn: [...(card.alsoOn ?? []), photo] }
              : card,
          ),
  }));
}

/**
 * [lists] with [cards], read off [photo] again, in place of all of its own. A card that was another
 * photo's too stays that photo's.
 */
export function rereadCards(lists: MadeCards[], photo: string, cards: Candidate[]): MadeCards[] {
  const own = lists.find(({ id }) => id === photo)?.cards ?? [];
  const without = lists.map((list) => ({
    ...list,
    cards:
      list.id === photo
        ? []
        : [
            ...list.cards.map((card) => notOn(card, photo)),
            ...own
              .filter(({ alsoOn }) => alsoOn?.[0] === list.id)
              .map((card) => notOn(card, list.id)),
          ],
  }));
  return withPhoto(without, photo, cards);
}

/** [lists] with [photo]'s cards as they were [before] it was read again; the others' stay. */
export function undoReread(lists: MadeCards[], photo: string, before: MadeCards[]): MadeCards[] {
  const own = before.find(({ id }) => id === photo)?.cards ?? [];
  const moved = new Set(own.map(({ id }) => id));
  const shared = new Set(
    before.flatMap(({ cards }) =>
      cards.filter(({ alsoOn }) => alsoOn?.includes(photo)).map(({ id }) => id),
    ),
  );
  return lists.map((list) => ({
    ...list,
    cards:
      list.id === photo
        ? own
        : list.cards
            .filter(({ id }) => !moved.has(id))
            .map((card) => {
              const alone = notOn(card, photo);
              return shared.has(card.id)
                ? { ...alone, alsoOn: [...(alone.alsoOn ?? []), photo] }
                : alone;
            }),
  }));
}

/** [card] as one not found on [photo]. */
function notOn(card: Candidate, photo: string): Candidate {
  return card.alsoOn ? { ...card, alsoOn: card.alsoOn.filter((id) => id !== photo) } : card;
}

/** The cards [card] makes in the form its section has now. */
export type CardsOf = (card: Candidate, photo: string) => CellsDraft[];

/** A card of the list as it was sent to be refined: the [index]th [candidate] made then. */
export type SentCard = { photo: string; candidate: string; index: number; draft: CellsDraft };

/** A candidate refined: what it was, and the ids of the rows in its place, each as included then. */
type Replaced = { before: Candidate; rows: ReadonlyMap<string, boolean | null> };

/**
 * What one refinement did to the list, over every request it took, and the way back, as the
 * phone's `ImportRefinement`.
 */
export type AppliedRefinement = {
  ask: RefineAsk["kind"];
  /** The rows whose card reads differently, those of cards there were none of, and those left out. */
  changed: ReadonlySet<string>;
  added: ReadonlySet<string>;
  leftOut: ReadonlySet<string>;
  /** How many cards were to change and could not be. */
  notDone: number;
  /** How many cards the user changed before their answer came, which keep the user's change. */
  overtaken: number;
  replaced: ReadonlyMap<string, Replaced>;
};

/** A refinement by [ask] that has done nothing yet. */
export function startRefinement(ask: RefineAsk["kind"]): AppliedRefinement {
  return {
    ask,
    changed: new Set(),
    added: new Set(),
    leftOut: new Set(),
    notDone: 0,
    overtaken: 0,
    replaced: new Map(),
  };
}

/** Whether [refinement] changed the list, so there is something to take back. */
export function didChange({ changed, added, leftOut }: AppliedRefinement): boolean {
  return changed.size + added.size + leftOut.size > 0;
}

/** The cards [candidates] of [lists] make now, each to be sent. */
export function sentCards(
  lists: MadeCards[],
  candidates: ReadonlySet<string>,
  cardsOf: CardsOf,
): SentCard[] {
  return lists.flatMap(({ id: photo, cards }) =>
    cards
      .filter((card) => candidates.has(card.id))
      .flatMap((card) =>
        cardsOf(card, photo).map((draft, index) => ({ photo, candidate: card.id, index, draft })),
      ),
  );
}

/**
 * [lists] with [answer] to the cards [sent] put into them, and [refinement] with what it did. A
 * card changed since it was sent, by an edit, its section's form or an undo, keeps what the user
 * made of it. A card added after none goes to the end of [photo]'s, or of the last photo's.
 */
export function applyRefinement(
  lists: MadeCards[],
  refinement: AppliedRefinement,
  answer: Refinement,
  sent: SentCard[],
  cardsOf: CardsOf,
  photo: string | undefined,
  newId: () => string,
): { lists: MadeCards[]; refinement: AppliedRefinement } {
  const changed = new Set(refinement.changed);
  const added = new Set(refinement.added);
  const leftOut = new Set(refinement.leftOut);
  const replaced = new Map(refinement.replaced);
  let { overtaken } = refinement;
  const after = answer.added.filter(({ from }) => from !== null);
  const bySource = Map.groupBy(sent, ({ candidate }) => candidate);

  /** The rows in [card]'s place, or [card] alone where the answer leaves it. */
  function rowsFor(card: Candidate, its: SentCard[], now: CellsDraft[]): Candidate[] {
    const touched = its.filter(
      ({ draft: { id } }) =>
        answer.changed.has(id) || answer.removed.has(id) || after.some(({ from }) => from === id),
    );
    if (touched.length === 0) return [card];
    if (
      now.length !== its.length ||
      its.some(({ index, draft }) => !sameBlocks(now[index]?.blocks, draft.blocks))
    ) {
      overtaken += touched.length;
      return [card];
    }
    const rows: Candidate[] = [];
    const included = new Map<string, boolean | null>();
    for (const { draft } of its) {
      const blocks = answer.changed.get(draft.id);
      const removed = answer.removed.has(draft.id);
      // A row whose one card reads as it did keeps its fields, still the user's to edit.
      const row: Candidate =
        !blocks && its.length === 1
          ? { ...card }
          : { ...card, id: draft.id, reverseId: newId(), cells: blocks ?? draft.blocks };
      if (blocks) changed.add(row.id);
      if (removed) {
        row.selected = false;
        leftOut.add(row.id);
      }
      rows.push(row);
      included.set(row.id, row.selected);
      for (const { from, blocks: more } of after) {
        if (from !== draft.id) continue;
        const further = { ...card, id: newId(), reverseId: newId(), cells: more };
        rows.push(further);
        included.set(further.id, further.selected);
        added.add(further.id);
      }
    }
    replaced.set(card.id, { before: card, rows: included });
    return rows;
  }

  let next = lists.map((list) => ({
    ...list,
    cards: list.cards.flatMap((card) => {
      const its = bySource.get(card.id);
      return its ? rowsFor(card, its, cardsOf(card, list.id)) : [card];
    }),
  }));
  const present = new Set(lists.flatMap(({ cards }) => cards.map(({ id }) => id)));
  for (const [candidate, its] of bySource) if (!present.has(candidate)) overtaken += its.length;

  const last = answer.added.filter(({ from }) => from === null);
  const target = next.find(({ id }) => id === photo) ?? next.at(-1);
  if (target && last.length > 0) {
    // At the end of the cards the page itself gave, whose identify cards wait to be chosen.
    const beside = target.cards.findLast((card) => !card.identify) ?? target.cards.at(-1);
    const rows = last.map(({ blocks }) => settled(blocks, beside, newId));
    for (const row of rows) added.add(row.id);
    next = next.map((list) =>
      list === target ? { ...list, cards: [...list.cards, ...rows] } : list,
    );
  }
  return {
    lists: next,
    refinement: {
      ...refinement,
      changed,
      added,
      leftOut,
      replaced,
      overtaken,
      notDone: refinement.notDone + answer.notDone.size,
    },
  };
}

/** A card made as [blocks] alone, under the topic of the one [beside] it. */
function settled(blocks: Block[], beside: Candidate | undefined, newId: () => string): Candidate {
  const kind = beside?.kind ?? "note";
  return {
    printed: printedOf({ kind, front: blocks, back: [] }),
    id: newId(),
    reverseId: newId(),
    front: [],
    back: [],
    cells: blocks,
    topic: beside?.topic ?? "",
    kind,
    identify: false,
    pronunciation: null,
    extras: [],
    selected: null,
  };
}

/** Whether two lists of blocks store the same card, whatever ids their blocks were given. */
function sameBlocks(a: Block[] | undefined, b: Block[]): boolean {
  const written = (blocks: Block[] | undefined) =>
    JSON.stringify(blocks?.map(({ type, v, payload }) => [type, v, payload]));
  return written(a) === written(b);
}

/**
 * [lists] with [refinement] taken back: each card it touched reads as before, and the ones it made
 * are gone. Other cards keep what the user did since, and a card the user included or left out
 * since stays so, where one choice stands for all it became.
 */
export function undoRefinement(lists: MadeCards[], refinement: AppliedRefinement): MadeCards[] {
  const source = new Map(
    [...refinement.replaced].flatMap(([id, { rows }]) => [...rows.keys()].map((row) => [row, id])),
  );
  return lists.map((list) => {
    const restored = new Set<string>();
    return {
      ...list,
      cards: list.cards.flatMap((card) => {
        const id = source.get(card.id);
        const entry = id === undefined ? undefined : refinement.replaced.get(id);
        if (id === undefined || !entry) return refinement.added.has(card.id) ? [] : [card];
        if (restored.has(id)) return [];
        restored.add(id);
        const now = list.cards.filter((row) => entry.rows.has(row.id));
        const [choice, ...others] = new Set(now.map((row) => row.selected));
        const chosen = now.some((row) => row.selected !== entry.rows.get(row.id));
        return chosen && choice !== undefined && others.length === 0
          ? [{ ...entry.before, selected: choice }]
          : [entry.before];
      }),
    };
  });
}

/** What [refinement] did, in the phone's words; null where it did nothing the user is told of. */
export function describeRefinement(refinement: AppliedRefinement): string[] {
  const { ask, changed, added, leftOut, overtaken, notDone } = refinement;
  const n = (count: number) => String(count);
  const did = () => {
    if (changed.size > 0 && ask === "easier") return `${n(changed.size)}장을 쉽게 바꿨어요`;
    if (changed.size > 0 && ask === "shorter") return `${n(changed.size)}장을 짧게 바꿨어요`;
    if (changed.size > 0 && ask === "split") return `${n(changed.size)}장을 나눴어요`;
    if (ask !== "text") return `${n(added.size)}장을 더 만들었어요`;
    if (added.size + leftOut.size === 0) return `${n(changed.size)}장을 바꿨어요`;
    if (added.size + changed.size === 0) return `${n(leftOut.size)}장을 뺐어요`;
    return "요청대로 바꿨어요";
  };
  return [
    ...(didChange(refinement) ? [did()] : []),
    ...(overtaken > 0 ? [`그동안 직접 편집한 ${n(overtaken)}장은 그대로 뒀어요`] : []),
    ...(notDone > 0 ? [`${n(notDone)}장은 바꾸지 못했어요`] : []),
  ];
}
