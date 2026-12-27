"use client";

import { useEffect, useRef, useState } from "react";
import { v7 } from "uuid";

import { readRefineAllowance } from "../actions";
import {
  type AppliedRefinement,
  applyRefinement,
  type CardsOf,
  didChange,
  type MadeCards,
  sentCards,
  startRefinement,
  undoRefinement,
} from "../made-cards";
import { refineCards } from "../refine-cards";
import {
  isUsedUp,
  maxRefineSets,
  type RefineAllowance,
  type RefineAsk,
  refineBatches,
  type RefineFailure,
} from "../refinement";
import type { UnreadPlace } from "../unread-place";
import type { ImportOwner } from "./use-import-owner";

/** The list a refinement reads and changes, as it is at the time of the call. */
type List = {
  read: () => MadeCards[];
  change: (next: (lists: MadeCards[]) => MadeCards[]) => void;
  cardsOf: CardsOf;
};

/** A photo the cards were made of, as refining needs it. */
export type RefinedPhoto = { id: string; upload?: File; sets: string[]; unread: UnreadPlace[] };

/**
 * Refines [list]'s cards, made of [photos], one refinement at a time, and takes the last one back,
 * as the phone's `ImportJob`. The user may go on changing the list meanwhile.
 * [keepUnread] puts back or takes out the places of a photo that were not read. A request refused as
 * another user's than [owner]'s ends the import.
 */
export function useRefinement(
  photos: RefinedPhoto[],
  list: List,
  keepUnread: (photo: string, unread: UnreadPlace[]) => void,
  owner: ImportOwner,
) {
  const [allowance, setAllowance] = useState<RefineAllowance | null>(null);
  // What the refinement under way was asked.
  const [refining, setRefining] = useState<RefineAsk["kind"] | null>(null);
  // The last refinement that changed the list, which the undo takes back, and the last one asked
  // for, whatever it did, with why it ended short.
  const [refined, setRefined] = useState<AppliedRefinement | null>(null);
  const [last, setLast] = useState<AppliedRefinement | null>(null);
  const [failure, setFailure] = useState<RefineFailure | null>(null);
  const run = useRef<AbortController | null>(null);
  const again = useRef<(() => void) | null>(null);
  const written = useRef<{ photo: string; unread: UnreadPlace[] } | null>(null);
  // What a request that answers after a render works on.
  const latest = useRef({ list, photos });
  useEffect(() => {
    latest.current = { list, photos };
  });
  useEffect(
    () => () => {
      run.current?.abort();
    },
    [],
  );

  const named = photos.flatMap((photo) => photo.sets).slice(-maxRefineSets);
  const sets = named.join(" ");
  useEffect(() => {
    if (!sets) return;
    let current = true;
    void readRefineAllowance(sets.split(" "))
      .catch(() => null)
      .then((read) => {
        if (current) setAllowance(read);
      });
    return () => {
      current = false;
    };
  }, [sets]);

  const open = allowance?.open === true;
  const canRefine = (photo: RefinedPhoto) => open && photo.sets.length > 0;

  /**
   * Sends each of [batches], the ids of its cards, with [ask], one after another, since the
   * function takes one at a time of a user. One that changed nothing, or that the model failed,
   * keeps no other from its turn; any other failure ends them.
   */
  async function refineEach(
    ask: RefineAsk,
    batches: string[][],
    photo?: RefinedPhoto,
    place?: UnreadPlace,
  ) {
    const sentBy = owner.id();
    if (run.current || sentBy === null || batches.flat().length === 0) return;
    const stop = new AbortController();
    run.current = stop;
    let result = startRefinement(ask.kind);
    let ended: RefineFailure | null = null;
    setLast(result);
    setFailure(null);
    setRefining(ask.kind);
    for (const batch of batches) {
      const { cardsOf, read, change } = latest.current.list;
      const sent = sentCards(read(), new Set(batch), cardsOf);
      const answer =
        sent.length > 0
          ? await refineCards(
              sent.map(({ draft }) => draft),
              ask,
              named,
              sentBy,
              stop.signal,
            )
          : undefined;
      if (stop.signal.aborted || answer === null) return;
      if (answer === "otherUser") {
        owner.end();
        return;
      }
      if (answer && "failure" in answer) {
        ended = answer.failure === "nothing" ? (ended ?? "nothing") : answer.failure;
      } else if (answer) {
        change((lists) => {
          const applied = applyRefinement(
            lists,
            result,
            answer,
            sent,
            latest.current.list.cardsOf,
            photo?.id,
            v7,
          );
          result = applied.refinement;
          return applied.lists;
        });
        setLast(result);
        if (didChange(result)) {
          setRefined(result);
          written.current = null;
        }
        if (photo && place && result.added.size > 0) {
          written.current = { photo: photo.id, unread: photo.unread };
          keepUnread(
            photo.id,
            photo.unread.filter((other) => other !== place),
          );
        }
        const { use } = answer;
        if (use) setAllowance((read) => read && { ...read, setLimit: use.limit, used: use.used });
      }
      if (ended === "notOpen") setAllowance(null);
      if (ended && ended !== "nothing" && ended !== "model") break;
    }
    run.current = null;
    setRefining(null);
    // A batch with nothing to change is no failure beside one that changed.
    setFailure(ended === "nothing" && didChange(result) ? null : ended);
  }

  /** Does [ask] to the cards of [candidates], in requests of as many as one may hold. */
  function refine(ask: Exclude<RefineAsk, { kind: "more" }>, candidates: string[]) {
    again.current = () => {
      refine(ask, candidates);
    };
    const { cardsOf, read } = latest.current.list;
    const drafts = Map.groupBy(
      sentCards(read(), new Set(candidates), cardsOf),
      ({ candidate }) => candidate,
    );
    void refineEach(
      ask,
      refineBatches([...drafts.keys()], (id) => (drafts.get(id) ?? []).map(({ draft }) => draft)),
    );
  }

  /**
   * Makes more cards from [photo], none the list holds: from the whole of it, or from what the user
   * [wrote] of [place], which is no longer unread once cards came of it. It counts as no photo.
   */
  function makeMore(photo: RefinedPhoto, wrote?: { place: UnreadPlace; text: string }) {
    if (!wrote && !photo.upload) return;
    again.current = () => {
      makeMore(photo, wrote);
    };
    const all = latest.current.list.read().flatMap(({ cards }) => cards.map(({ id }) => id));
    const material = wrote
      ? ({ kind: "text", text: wrote.text } as const)
      : photo.upload && ({ kind: "photo", photo: photo.upload } as const);
    if (material) void refineEach({ kind: "more", material }, [all], photo, wrote?.place);
  }

  /** Stops the refinement under way; what it changed so far stays. */
  function stop() {
    run.current?.abort();
    run.current = null;
    setRefining(null);
  }

  function undo() {
    if (!refined) return;
    list.change((lists) => undoRefinement(lists, refined));
    if (written.current) keepUnread(written.current.photo, written.current.unread);
    forget();
  }

  /** Forgets every refinement, with the list it was of. */
  function forget() {
    stop();
    written.current = null;
    setRefined(null);
    setLast(null);
    setFailure(null);
  }

  return {
    open,
    canRefine,
    usedUp: isUsedUp(allowance, failure),
    refining,
    refined,
    last,
    failure,
    refine,
    makeMore,
    stop,
    undo,
    forget,
    retry: () => {
      again.current?.();
    },
    /** Puts away what is said of the last refinement; what it changed stays. */
    dismiss: () => {
      setLast(refined);
      setFailure(null);
    },
  };
}
