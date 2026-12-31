"use client";

import { useEffect, useRef, useState } from "react";

import { readRereadAllowance } from "../actions";
import { type MadeCards, rereadCards, undoReread } from "../made-cards";
import { maxRefineSets } from "../refinement";
import { type RereadAllowance, type RereadFailure, rereadPhoto } from "../reread";
import type { ImportOwner } from "./use-import-owner";
import type { Photo } from "./use-photo-reading";

/** What of a photo reading it again changes beside its cards. */
type Told = Pick<Photo, "unread" | "cut">;

/**
 * Reads one of [photos] again for new cards in place of all of its own, once for each, and takes
 * the last one back. [update] changes what is told of a photo, and [replaced] says that its cards
 * were. A request refused as another user's than [owner]'s ends the import.
 */
export function useReread(
  photos: Photo[],
  list: {
    read: () => MadeCards[];
    change: (next: (lists: MadeCards[]) => MadeCards[]) => void;
  },
  update: (photo: string, told: Told & { readShort?: true }) => void,
  replaced: () => void,
  owner: ImportOwner,
) {
  const [allowance, setAllowance] = useState<RereadAllowance | null>(null);
  const [rereading, setRereading] = useState<string | null>(null);
  // The photos the service said it reads no more, whatever the allowance says of them.
  const [refused, setRefused] = useState<ReadonlySet<string>>(new Set());
  const [again, setAgain] = useState<ReadonlySet<string>>(new Set());
  const [failure, setFailure] = useState<{ photo: Photo; why: RereadFailure } | null>(null);
  const [done, setDone] = useState<{ photo: string; before: MadeCards[]; told: Told } | null>(null);
  const run = useRef<AbortController | null>(null);
  const latest = useRef({ list, update, replaced });
  useEffect(() => {
    latest.current = { list, update, replaced };
  });
  useEffect(
    () => () => {
      run.current?.abort();
    },
    [],
  );

  const sets = photos
    .flatMap((photo) => photo.sets.at(-1) ?? [])
    .slice(-maxRefineSets)
    .join(" ");
  // Counted up to ask again, after a photo was read again or could not be.
  const [asked, setAsked] = useState(0);
  useEffect(() => {
    if (!sets) return;
    let current = true;
    void readRereadAllowance(sets.split(" "))
      .catch(() => null)
      .then((read) => {
        if (current) setAllowance(read);
      });
    return () => {
      current = false;
    };
  }, [sets, asked]);

  function can(photo: Photo): boolean {
    const set = photo.sets.at(-1);
    return !!set && !!photo.upload && !refused.has(photo.id) && !!allowance?.available.has(set);
  }
  /** Whether [photo] was not read again and only the month's limit stands in its way. */
  function isMonthUsed(photo: Photo): boolean {
    const set = photo.sets.at(-1);
    return (
      !!set && !refused.has(photo.id) && allowance?.leftMonth === 0 && !allowance.done.has(set)
    );
  }

  /** Whether [photo] was read again, which is done once for each. */
  function isAlready(photo: Photo): boolean {
    const set = photo.sets.at(-1);
    return !can(photo) && (again.has(photo.id) || (!!set && !!allowance?.done.has(set)));
  }

  async function reread(photo: Photo) {
    const set = photo.sets.at(-1);
    const sentBy = owner.id();
    if (run.current || sentBy === null || !set || !photo.upload || !can(photo)) return;
    const stop = new AbortController();
    run.current = stop;
    setFailure(null);
    setRereading(photo.id);
    const part = await rereadPhoto(photo.upload, set, sentBy, stop.signal);
    if (!part || stop.signal.aborted) return;
    if (part === "otherUser") {
      owner.end();
      return;
    }
    run.current = null;
    setRereading(null);
    setAsked((count) => count + 1);
    if ("failure" in part) {
      setFailure({ photo, why: part.failure });
      if (part.failure === "expired" || part.failure === "refused")
        setRefused((ids) => new Set(ids).add(photo.id));
      return;
    }
    const before = latest.current.list.read();
    latest.current.list.change((lists) => rereadCards(lists, photo.id, part.cards));
    latest.current.update(photo.id, {
      unread: part.unread ?? [],
      cut: part.cut,
      readShort: true,
    });
    setRefused((ids) => new Set(ids).add(photo.id));
    setAgain((ids) => new Set(ids).add(photo.id));
    setDone({ photo: photo.id, before, told: { unread: photo.unread, cut: photo.cut } });
    latest.current.replaced();
  }

  /** Forgets the last photo read again, with the list it was of. */
  function forget() {
    run.current?.abort();
    run.current = null;
    setRereading(null);
    setFailure(null);
    setDone(null);
  }

  return {
    can,
    isMonthUsed,
    isAlready,
    last: done?.photo ?? null,
    rereading: rereading !== null,
    reread: (photo: Photo) => {
      void reread(photo);
    },
    failure: failure?.why ?? null,
    /** Reads the photo that failed again; null where that cannot help. */
    retry:
      failure?.why === "passing" && can(failure.photo)
        ? () => {
            void reread(failure.photo);
          }
        : null,
    /** Puts the cards that were read again back as they were; null where there are none. */
    undo: done
      ? () => {
          list.change((lists) => undoReread(lists, done.photo, done.before));
          update(done.photo, done.told);
          setDone(null);
        }
      : null,
    dismiss: () => {
      setFailure(null);
    },
    forget,
  };
}
