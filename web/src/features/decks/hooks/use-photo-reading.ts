"use client";

import { useEffect, useEffectEvent, useRef, useState } from "react";
import { v7 } from "uuid";
import { readAllowance } from "../actions";
import { preparePhoto, readPhoto } from "../extract-photo";
import { type MadeCards, withPhoto } from "../made-cards";
import { describeFailure, isRetryable, type PhotoFailure } from "../photo-failure";
import { type Allowance, roomIn } from "../photo-allowance";
import { appendCandidates, type Candidate } from "../photo-candidates";
import { areOfPdf } from "../photo-name";
import type { UnreadPlace } from "../unread-place";
import type { ImportOwner } from "./use-import-owner";

/** A photo's place in the job, as the phone's `PhotoState`. */
export type PhotoState =
  | { kind: "waiting" }
  /** [resting] while it waits to be sent again, the function having been too busy to take it. */
  | { kind: "reading"; resting?: boolean }
  | { kind: "read"; cards: Candidate[] }
  | { kind: "failed"; failure: PhotoFailure };
/** A photo, with what was read off its page so far while the rest of it is read. */
export type Photo = {
  id: string;
  file: File;
  url: string;
  upload?: File;
  /** The page of a PDF it shows, from 1. */
  page?: number;
  readSoFar?: Candidate[];
  /** The sets the function made of its cards, one for each time its page was read from the start. */
  sets: string[];
  /** What could not be read of it, without what the user has written by hand since. */
  unread: UnreadPlace[];
  /** Whether a place of it was ever not read, or it was read again. Nothing takes it back. */
  readShort: boolean;
  /** Whether its page held more cards than were made. */
  cut: boolean;
  state: PhotoState;
};

/** A photo to read: the [file] chosen, and what is sent of it where that was prepared already, and the page of a PDF it shows. */
export type ChosenPhoto = { file: File; upload?: File; page?: number };

/** The most photos one import holds, as the phone's `maxPhotosPerImport`. */
export const maxPhotos = 50;
/** The most photos read at once, as the phone's `photosReadAtOnce`; the rest wait their turn. */
const photosReadAtOnce = 3;
/** How often a photo the function was too busy to take is sent again, and over how long, in ms, those are spread. */
const maxResends = 2;
const resendSpread = 3000;

/** [photo]'s cards; none until it is read. */
export function cardsRead({ state }: Photo): Candidate[] {
  return state.kind === "read" ? state.cards : [];
}

/**
 * The photo import's photos and their reading: the photos [chosen] start it, read a few at a time in order
 * within the user's allowance. The list opens once none is left to read, or on [showCards] once
 * one is. [say] shows a message under the list, cleared as a batch starts and set when the
 * allowance refuses one added there. No photo is sent before [owner] says whose the import is, and
 * one refused as another user's ends it.
 */
export function usePhotoReading(
  chosen: ChosenPhoto[],
  say: (message: string) => void,
  owner: ImportOwner,
) {
  const [photos, setPhotos] = useState(() => photosOf(chosen, maxPhotos));
  const photosRef = useRef(photos);
  // The photos read together now, whose progress the screen shows.
  const [batch, setBatch] = useState<string[]>(() => photos.map((photo) => photo.id));
  const [jobFailure, setJobFailure] = useState<PhotoFailure | null>(null);
  const [note, setNote] = useState("");
  // Whether the service counted no photo that failed; false until it has said so.
  const [uncounted, setUncounted] = useState(false);
  // The plan's period of its limit; null where it has none or it is not known.
  const [period, setPeriod] = useState<"day" | "month" | null>(null);
  // What was left as the photos were first sent, and how many were read since.
  const before = useRef<{ allowance: Allowance | null; read: number }>({
    allowance: null,
    read: 0,
  });
  const [showing, setShowing] = useState(false);
  const reads = useRef(new Map<string, AbortController>());
  const closed = useRef(false);
  // Until when no photo is sent, and what sends the next one then.
  const restUntil = useRef(0);
  const wake = useRef<ReturnType<typeof setTimeout>>(undefined);
  const started = useRef(false);

  function change(next: (current: Photo[]) => Photo[]) {
    photosRef.current = next(photosRef.current);
    setPhotos(photosRef.current);
  }
  function update(id: string, fields: Partial<Photo>) {
    change((current) =>
      current.map((photo) => (photo.id === id ? { ...photo, ...fields } : photo)),
    );
  }
  /** Leaves out the photos [keep] refuses, stopping their reads, and returns the photos left. */
  function remove(keep: (photo: Photo) => boolean): Photo[] {
    for (const photo of photosRef.current) {
      if (keep(photo)) continue;
      reads.current.get(photo.id)?.abort();
      URL.revokeObjectURL(photo.url);
    }
    change((current) => current.filter(keep));
    return photosRef.current;
  }
  /** Reads [photo] to its end and answers its cards or its failure; null once it was stopped. */
  async function readOne(
    photo: Photo,
    sentBy: string,
    signal: AbortSignal,
  ): Promise<Candidate[] | { failure: PhotoFailure } | null> {
    let upload = photo.upload;
    if (!upload) {
      const prepared = await preparePhoto(photo.file);
      if (!(prepared instanceof File)) return { failure: prepared };
      upload = prepared;
      update(photo.id, { upload });
    }
    let { sets } = photo;
    let cards: Candidate[] = [];
    let cursor: string | null = null;
    for (let resends = 0; ; resends += 1) {
      let busy = false;
      for await (const part of readPhoto(upload, sentBy, signal, cursor)) {
        if (signal.aborted) return null;
        if (part === "otherUser") {
          stopReading();
          owner.end();
          return null;
        }
        if ("busy" in part) {
          busy = true;
          restUntil.current = Math.max(restUntil.current, Date.now() + part.busy);
          break;
        }
        if ("failure" in part) return part;
        if (part.setId && !sets.includes(part.setId)) sets = [...sets, part.setId];
        cards = appendCandidates(cards, part.cards);
        update(photo.id, {
          readSoFar: cards,
          sets,
          cut: part.cut,
          ...(part.unread && { unread: part.unread }),
          ...(part.unread?.length && { readShort: true }),
        });
        ({ cursor } = part);
        if (cursor === null) return cards;
      }
      if (!busy) return null;
      if (resends === maxResends) return { failure: { kind: "service" } };
      update(photo.id, { state: { kind: "reading", resting: true } });
      while (Date.now() < restUntil.current && !signal.aborted) {
        await pause(restUntil.current - Date.now());
        await pause(Math.random() * resendSpread);
      }
      if (signal.aborted) return null;
      update(photo.id, { state: { kind: "reading" } });
      pump();
    }
  }
  /**
   * Ends the reading of photo [id] with the cards it gave so far, as one whose page held more, and
   * answers whether there were any: the function counted it with the first of them.
   */
  function keepSoFar(id: string): boolean {
    const cards = photosRef.current.find((photo) => photo.id === id)?.readSoFar;
    if (!cards?.length) return false;
    update(id, { state: { kind: "read", cards: [] }, readSoFar: undefined, cut: true });
    changeCards((lists) => withPhoto(lists, id, cards));
    before.current.read += 1;
    return true;
  }
  /**
   * Reads the waiting photos in order, [photosReadAtOnce] of them at a time; none while the
   * function rests, nor before those it was too busy to take are sent again.
   */
  function pump() {
    clearTimeout(wake.current);
    const sentBy = owner.id();
    if (sentBy === null || closed.current || photosRef.current.some(isResting)) return;
    const rest = restUntil.current - Date.now();
    if (rest > 0) {
      wake.current = setTimeout(pump, rest);
      return;
    }
    while (reads.current.size < photosReadAtOnce) {
      const next = photosRef.current.find((photo) => photo.state.kind === "waiting");
      if (!next) return;
      const read = new AbortController();
      reads.current.set(next.id, read);
      update(next.id, { state: { kind: "reading" } });
      void readOne(next, sentBy, read.signal)
        // Whatever went wrong, the photo is not left as being read.
        .catch(() => ({ failure: { kind: "service" } as const }))
        .then((result) => {
          // A photo left out while it was read keeps nothing of its answer.
          if (!result || read.signal.aborted) return;
          if ("failure" in result) {
            if (!keepSoFar(next.id))
              update(next.id, { state: { kind: "failed", failure: result.failure } });
          } else {
            update(next.id, { state: { kind: "read", cards: [] }, readSoFar: undefined });
            changeCards((lists) => withPhoto(lists, next.id, result));
            before.current.read += 1;
          }
        })
        .finally(() => {
          reads.current.delete(next.id);
          pump();
          void askCounted();
        });
    }
  }
  /**
   * Once none is being read, asks the service whether the photos that failed were counted: what is
   * left says so. A count that cannot be told is taken for one.
   */
  async function askCounted() {
    const settled = () => !photosRef.current.some(isUnderWay);
    if (!settled() || !photosRef.current.some(({ state }) => state.kind === "failed")) return;
    const first = before.current;
    if (first.allowance?.kind !== "limited") return;
    const { remaining } = first.allowance;
    const now = await readAllowance().catch(() => null);
    if (closed.current || !settled() || before.current !== first) return;
    setUncounted(now?.kind === "limited" && now.remaining >= remaining - first.read);
  }
  /**
   * Whether the waiting photos may be sent, the import being known to be the signed-in user's;
   * where nobody could say, they fail as offline ones do, and trying again asks anew.
   */
  async function claim(): Promise<boolean> {
    const known = (await owner.claim()) !== null;
    if (closed.current) return false;
    if (!known)
      change((current) =>
        current.map((photo) =>
          photo.state.kind === "waiting"
            ? { ...photo, state: { kind: "failed", failure: { kind: "offline" } } }
            : photo,
        ),
      );
    return known;
  }
  /** Sends nothing more, and gives up what is being read. */
  function stopReading() {
    closed.current = true;
    clearTimeout(wake.current);
    for (const read of reads.current.values()) read.abort();
  }
  /** Each photo read, with its cards. */
  function readCards(): MadeCards[] {
    return photosRef.current
      .filter((photo) => photo.state.kind === "read")
      .map((photo) => ({ id: photo.id, cards: cardsRead(photo) }));
  }
  /** Puts what [next] makes of the read photos' cards in their place. */
  function changeCards(next: (lists: MadeCards[]) => MadeCards[]) {
    const made = new Map(next(readCards()).map(({ id, cards }) => [id, cards]));
    change((current) =>
      current.map((photo) => {
        const cards = made.get(photo.id);
        return cards ? { ...photo, state: { kind: "read", cards } } : photo;
      }),
    );
  }
  async function addBatch(files: File[]) {
    const added = photosOf(
      files.map((file) => ({ file })),
      maxPhotos - photosRef.current.length,
    );
    if (!added.length) return;
    // Photos added while others are read join them.
    const under = photosRef.current.some((photo) => isUnderWay(photo));
    setBatch((current) => [...(under ? current : []), ...added.map((photo) => photo.id)]);
    setShowing(false);
    change((current) => [...current, ...added]);
    await startBatch(added, true);
  }
  async function startBatch(added: Photo[], toList: boolean) {
    say("");
    setNote("");
    setUncounted(false);
    if (!(await claim())) return;
    // Where the allowance cannot be read every photo is sent, and a refusal shows on its photo.
    const allowance = await readAllowance().catch(() => null);
    if (closed.current) return;
    if (allowance) setPeriod(allowance.kind === "limited" ? allowance.period : null);
    const ofPdf = areOfPdf(added);
    const room = roomIn(allowance, ofPdf);
    // Photos that failed before, or that are read now, may be counted already, which what is left
    // does not tell.
    const others = photosRef.current.filter(({ id }) => !added.some((photo) => photo.id === id));
    if (!others.some((photo) => photo.state.kind === "failed" || isUnderWay(photo)))
      before.current = { allowance, read: 0 };
    if (allowance && room < added.length) {
      const left = new Set(added.slice(room).map((photo) => photo.id));
      remove((photo) => !left.has(photo.id));
      if (room === 0) {
        // With some left the service takes none of these now, as a PDF's pages once it closed them.
        const failure: PhotoFailure =
          allowance.kind === "limited" && allowance.remaining === 0
            ? { kind: "limit", limit: allowance.limit, period: allowance.period }
            : { kind: "unavailable" };
        if (toList) say(describeFailure(failure, ofPdf));
        else setJobFailure(failure);
        return;
      }
      const count = `${String(room)}${ofPdf ? "쪽" : "장"}`;
      setNote(
        allowance.kind === "limited" && room === allowance.remaining
          ? `${allowance.period === "day" ? "오늘" : "이번 달"} ${count} 더 만들 수 있어요. 처음 ${count}만 읽어요.`
          : `한 번에 ${count}까지 만들 수 있어요. 처음 ${count}만 읽어요.`,
      );
    }
    pump();
  }
  /** Reads [files] in place of every photo and its cards. */
  function replace(files: File[]) {
    setJobFailure(null);
    setShowing(false);
    remove(() => false);
    const added = photosOf(
      files.map((file) => ({ file })),
      maxPhotos,
    );
    setBatch(added.map((photo) => photo.id));
    change(() => added);
    void startBatch(added, false);
  }
  // The photos chosen before the sheet opened start the job, once.
  const begin = useEffectEvent(() => {
    if (started.current) return;
    started.current = true;
    void startBatch(photosRef.current, false);
  });
  const leave = useEffectEvent(stopReading);
  useEffect(() => {
    closed.current = false;
    begin();
    return () => {
      leave();
    };
  }, []);
  useEffect(
    () => () => {
      for (const photo of photosRef.current) URL.revokeObjectURL(photo.url);
    },
    [],
  );

  /** Sends again every photo whose failure sending again can help. */
  function retryFailed() {
    const again = photosRef.current.filter(
      ({ state }) => state.kind === "failed" && isRetryable(state.failure),
    );
    setUncounted(false);
    if (!photosRef.current.some((photo) => isUnderWay(photo)))
      setBatch(again.map((photo) => photo.id));
    for (const photo of again) update(photo.id, { state: { kind: "waiting" } });
    void claim().then((known) => {
      if (known) pump();
    });
  }
  /**
   * Leaves out the photos not sent yet, which then count for nothing, those waiting to be sent
   * again among them. Those sent are counted already, so they are read on and their cards join the
   * others; one whose page waits to be read on keeps the cards it has.
   */
  function stopSending() {
    for (const { id } of photosRef.current.filter(isResting))
      if (keepSoFar(id)) reads.current.get(id)?.abort();
    remove((photo) => photo.state.kind !== "waiting" && !isResting(photo));
  }
  /** Ends the photos read in part with the cards they have; whether there were any. */
  function keepPartlyRead(): boolean {
    const partly = photosRef.current.filter(
      ({ state, readSoFar }) => state.kind === "reading" && readSoFar?.length,
    );
    for (const { id } of partly) if (keepSoFar(id)) reads.current.get(id)?.abort();
    return partly.length > 0;
  }
  function changeCandidate(card: Candidate) {
    changeCards((lists) =>
      lists.map((list) => ({
        ...list,
        cards: list.cards.map((item) => (item.id === card.id ? card : item)),
      })),
    );
  }

  return {
    photos,
    batch: photos.filter((photo) => batch.includes(photo.id)),
    reading: photos.some((photo) => isUnderWay(photo)),
    jobFailure,
    note,
    /** Whether the user chose to see the cards there are while others are read. */
    showing,
    showCards: () => {
      setShowing(true);
    },
    remove,
    addBatch,
    replace,
    retryFailed,
    uncounted,
    period,
    keepPartlyRead,
    /** Null while no photo waits to be sent. */
    stopSending: photos.some((photo) => photo.state.kind === "waiting" || isResting(photo))
      ? stopSending
      : null,
    update,
    readCards,
    changeCards,
    changeCandidate,
  };
}

/** Whether [photo] is being read or waits to be. */
function isUnderWay({ state }: Photo): boolean {
  return state.kind === "waiting" || state.kind === "reading";
}

/** Whether [photo] waits to be sent again. */
function isResting({ state }: Photo): boolean {
  return state.kind === "reading" && state.resting === true;
}

function pause(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/** Up to [room] of [chosen] as photos waiting to be read, each with a URL for its thumbnail. */
function photosOf(chosen: ChosenPhoto[], room: number): Photo[] {
  return chosen.slice(0, Math.max(0, room)).map(({ file, upload, page }) => ({
    id: v7(),
    file,
    upload,
    page,
    url: URL.createObjectURL(upload ?? file),
    sets: [],
    unread: [],
    readShort: false,
    cut: false,
    state: { kind: "waiting" },
  }));
}
