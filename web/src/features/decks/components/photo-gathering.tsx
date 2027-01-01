"use client";

import { useEffect, useEffectEvent, useRef, useState } from "react";
import { v7 } from "uuid";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";
import { canShow } from "@/design/can-show";
import { PlusLink } from "@/design/plus-link";
import { readAllowance } from "../actions";
import { preparePhoto } from "../extract-photo";
import { useDragOrder } from "../hooks/use-drag-order";
import { useImportOwner } from "../hooks/use-import-owner";
import type { ChosenPhoto } from "../hooks/use-photo-reading";
import { type Allowance, defaultPick, describeAllowance, roomIn } from "../photo-allowance";
import { describeFailure } from "../photo-failure";
import { MakingScreen } from "./making-screen";
import { PhotoSourceButton, PhotoSourceSheet } from "./photo-source";
import { LargePhoto, PhotoStrip } from "./photo-strip";
import { PhotoViewer } from "./photo-viewer";

/** A photo gathered: turned by [turns] quarters from its [file], as [upload] then holds it. */
type Gathered = ChosenPhoto & { id: string; url: string; turns: number };

/**
 * The first [room] of [files] to gather beside [held], a file picked twice taken once, and those
 * there is no room for, [spare].
 */
function gathered(
  files: File[],
  held: Gathered[],
  room: number,
): { more: Gathered[]; spare: Gathered[] } {
  const known = new Set(held.map(({ file }) => sameness(file)));
  const fresh = files.filter((file) => {
    const key = sameness(file);
    return !known.has(key) && known.add(key);
  });
  const photos = fresh.map((file) => ({
    id: v7(),
    file,
    url: URL.createObjectURL(file),
    turns: 0,
  }));
  const most = Math.max(0, room);
  return { more: photos.slice(0, most), spare: photos.slice(most) };
}

/** What two picks of one file share. */
function sameness({ name, size, lastModified }: File): string {
  return [name, size, lastModified].join("/");
}

/** Where a photo stands before any is read. */
const waiting = { kind: "waiting" } as const;

/**
 * "사진 n장": the photos before cards are [make]d of them. Each can be turned and taken out, and
 * several put in order; more are added while the user's plan has room for them at once. Nothing is
 * sent from here.
 */
export function PhotoGathering({
  files,
  make,
  close,
}: {
  files: File[];
  /** Makes cards of the photos, [owner] the user they are of; null while nobody could say. */
  make: (photos: ChosenPhoto[], owner: string | null) => void;
  close: () => void;
}) {
  const [first] = useState(() => gathered(files, [], defaultPick));
  const [photos, setPhotos] = useState(first.more);
  const latest = useRef(photos);
  // Picked past the room there is: they take the places of those the browser cannot show.
  const spare = useRef(first.spare);
  const [shown, setShown] = useState(photos[0]?.id);
  // Undefined until the service has answered, or could not.
  const [allowance, setAllowance] = useState<Allowance | null>();
  const [message, setMessage] = useState(first.spare.length ? keptOnly(defaultPick) : "");
  // Where the photo last moved stands, for a screen reader.
  const [place, setPlace] = useState("");
  const [turning, setTurning] = useState(false);
  const [adding, setAdding] = useState(false);
  const [viewing, setViewing] = useState(false);
  const [discarding, setDiscarding] = useState(false);
  const { hidden, claim, id: ownerId } = useImportOwner(close);
  const room = roomIn(allowance ?? null);

  function change(next: Gathered[]) {
    const kept = new Set([...next, ...spare.current].map(({ url }) => url));
    for (const { url } of latest.current) if (!kept.has(url)) URL.revokeObjectURL(url);
    latest.current = next;
    setPhotos(next);
  }
  function done(list: Gathered[]) {
    make(
      list.map(({ file, upload }) => ({ file, upload })),
      ownerId(),
    );
  }
  const settle = useEffectEvent((read: Allowance | null) => {
    setAllowance(read);
    const most = roomIn(read);
    // With none left the making says so, sending nothing.
    if (most === 0) done(latest.current);
    else if (latest.current.length > most) {
      spare.current = [...latest.current.slice(most), ...spare.current];
      change(latest.current.slice(0, most));
      setMessage(keptOnly(most, read));
    }
  });
  /** Closes, once the user agrees that the photos go where several are gathered. */
  function leave() {
    if (latest.current.length > 1) setDiscarding(true);
    else close();
  }
  /**
   * Leaves out those of [added] the browser cannot show, the next picked taking their places, or,
   * with no other, says so of the one.
   */
  async function check(added: Gathered[]) {
    const shows = await Promise.all(added.map(({ url }) => canShow(url)));
    const bad = new Set(added.filter((_, at) => !shows[at]).map(({ id }) => id));
    const kept = latest.current.filter(({ id }) => !bad.has(id));
    const lost = latest.current.length - kept.length;
    if (!lost) return;
    setMessage(describeFailure({ kind: "unreadable" }));
    const next = spare.current.splice(0, lost);
    if (kept.length + next.length) change([...kept, ...next]);
    if (next.length) await check(next);
  }
  const checkFirst = useEffectEvent(() => {
    void check(latest.current);
  });
  useEffect(() => {
    checkFirst();
  }, []);
  // The photos are the user's who picked them, before any is sent.
  const own = useEffectEvent(() => {
    void claim();
  });
  useEffect(() => {
    own();
  }, []);
  useEffect(() => {
    let current = true;
    void readAllowance()
      .catch(() => null)
      .then((read) => {
        if (current) settle(read);
      });
    return () => {
      current = false;
    };
  }, []);
  useEffect(
    () => () => {
      for (const { url } of [...latest.current, ...spare.current]) URL.revokeObjectURL(url);
    },
    [],
  );

  const at = Math.max(
    0,
    photos.findIndex(({ id }) => id === shown),
  );
  const large = photos[at];

  function move(from: number, to: number) {
    const next = [...latest.current];
    const [moved] = next.splice(from, 1);
    if (!moved || to < 0 || to > next.length) return;
    next.splice(to, 0, moved);
    change(next);
    setShown(moved.id);
    setPlace(`${String(to + 1)}번째로 옮겼어요`);
  }
  const drag = useDragOrder(move);
  async function turn(photo: Gathered) {
    setTurning(true);
    setMessage("");
    const turns = (photo.turns + 1) % 4;
    const upload = await preparePhoto(photo.file, turns);
    setTurning(false);
    if (!(upload instanceof File)) {
      setMessage(describeFailure(upload));
      return;
    }
    const url = URL.createObjectURL(upload);
    change(
      latest.current.map((item) => (item.id === photo.id ? { ...item, turns, upload, url } : item)),
    );
  }
  function takeOut(photo: Gathered) {
    const next = latest.current.filter(({ id }) => id !== photo.id);
    if (!next.length) {
      close();
      return;
    }
    setMessage("");
    setShown((next[at] ?? next.at(-1))?.id);
    change(next);
  }
  function add(chosen: File[]) {
    setAdding(false);
    const { more, spare: rest } = gathered(chosen, latest.current, room - latest.current.length);
    for (const { url } of spare.current) URL.revokeObjectURL(url);
    spare.current = rest;
    setMessage(rest.length ? keptOnly(room, allowance) : "");
    if (!more.length) return;
    change([...latest.current, ...more]);
    setShown(more[0]?.id);
    void check(more);
  }

  if (hidden || !large) return null;
  const several = photos.length > 1;
  const moreAtOnce = room > 1;
  const line = describeAllowance(allowance ?? null);
  const picture = (
    <LargePhoto
      url={large.url}
      label={`사진 ${String(at + 1)} 크게 보기`}
      open={() => {
        setViewing(true);
      }}
    />
  );
  return (
    <MakingScreen
      title={`사진 ${String(photos.length)}장`}
      lines={
        <div aria-live="polite" className="mt-1 mb-4 text-note break-keep text-muted">
          {line && <p>{line}</p>}
          {message && <p>{message}</p>}
        </div>
      }
      beside={picture}
      close={leave}
      actions={
        <div className="px-gutter lg:px-0">
          <button
            type="button"
            disabled={turning || allowance === undefined}
            onClick={() => {
              done(photos);
            }}
            className={`${buttonClass("primary", "cta")} w-full`}
          >
            {several ? `${String(photos.length)}장으로 카드 만들기` : "카드 만들기"}
          </button>
        </div>
      }
    >
      <div className="flex flex-1 flex-col lg:hidden">{picture}</div>
      <div className="flex shrink-0 flex-col gap-3 pt-4 lg:pt-0">
        <div className="flex flex-wrap gap-1.5 lg:order-last">
          <button
            type="button"
            disabled={turning}
            onClick={() => {
              void turn(large);
            }}
            className={`${buttonClass("flatTonal", "row")} min-w-fit flex-1`}
          >
            <AppIcon name="rotate" className="size-small-icon" />
            돌리기
          </button>
          <button
            type="button"
            disabled={turning}
            onClick={() => {
              takeOut(large);
            }}
            className={`${buttonClass("flatTonal", "row")} min-w-fit flex-1`}
          >
            빼기
          </button>
        </div>
        {several && (
          <div className="flex items-center">
            <p role="status" className="sr-only">
              {place}
            </p>
            <p className="min-w-0 flex-1 text-note break-keep text-muted">
              끌어서 순서를 바꿀 수 있어요
            </p>
            {[
              { label: "앞으로 옮기기", to: at - 1, icon: "move-earlier" as const },
              { label: "뒤로 옮기기", to: at + 1, icon: "move-later" as const },
            ].map(({ label, to, icon }) => (
              <button
                key={label}
                type="button"
                aria-label={`사진 ${withObject(at + 1)} ${label}`}
                // Kept in the order of focus at either end, where it does nothing.
                aria-disabled={turning || to < 0 || to >= photos.length}
                onClick={() => {
                  if (!turning && to >= 0 && to < photos.length) move(at, to);
                }}
                className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-chip text-ink outline-ink focus-visible:outline-2 aria-disabled:opacity-40"
              >
                <AppIcon name={icon} className="size-small-icon" />
              </button>
            ))}
          </div>
        )}
        <div className="flex items-center gap-3">
          <PhotoStrip
            photos={photos.map(({ id, url }) => ({ id, url, state: waiting }))}
            shown={large.id}
            show={setShown}
            drag={several && !turning ? drag : undefined}
            end={
              moreAtOnce &&
              photos.length < room && (
                <li className="shrink-0">
                  <PhotoSourceButton
                    label="사진 더하기"
                    multiple
                    ask={() => {
                      setAdding(true);
                    }}
                    pick={add}
                    className="pressable flex h-19.5 w-15 items-center justify-center rounded-chip lg:h-31 lg:w-24 bg-surface text-accent outline-offset-2 outline-ink focus-visible:outline-2"
                  >
                    <AppIcon name="plus" />
                  </PhotoSourceButton>
                </li>
              )
            }
          />
          {!moreAtOnce && allowance?.kind === "limited" && allowance.free && (
            <p className="text-note break-keep text-muted">
              여러 장은 플러스에서 만들 수 있어요
              <PlusLink close={close} />
            </p>
          )}
        </div>
      </div>
      {adding && (
        <PhotoSourceSheet
          title="사진 더하기"
          multiple
          pick={add}
          close={() => {
            setAdding(false);
          }}
        />
      )}
      {viewing && (
        <PhotoViewer
          urls={photos.map(({ url }) => url)}
          at={at}
          turn={(to) => {
            setShown(photos[to]?.id);
          }}
          close={() => {
            setViewing(false);
          }}
        />
      )}
      {discarding && (
        <Confirm
          title="고른 사진을 버릴까요?"
          consequence={`사진 ${String(photos.length)}장을 다시 골라야 해요`}
          confirmLabel="버리기"
          destructive
          onConfirm={close}
          close={() => {
            setDiscarding(false);
          }}
        />
      )}
    </MakingScreen>
  );
}

/** [number] with the object's particle its reading takes: "1을", "2를". */
function withObject(number: number): string {
  return `${String(number)}${[2, 4, 5, 9].includes(number % 10) ? "를" : "을"}`;
}

/** That only the first [count] of the photos chosen were kept, or, where [allowance] takes one at once, that it does. */
function keptOnly(count: number, allowance?: Allowance | null): string {
  return allowance?.pick === 1
    ? "한 번에 1장만 담을 수 있어요"
    : `처음 ${String(count)}장만 담았어요`;
}
