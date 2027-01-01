"use client";

import Link from "next/link";
import {
  type MouseEvent,
  type ReactNode,
  type RefObject,
  useEffect,
  useId,
  useRef,
  useState,
} from "react";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";

import { readNextReview } from "../read-next-review";

/** The titles of the stops a session makes. */
const titles: Record<"reached" | "cleared" | "allSeen" | "noteSeen", ReactNode> = {
  reached: "오늘 목표 달성!",
  cleared: "밀린 카드 다 봤어요!",
  // The last two words stay on one line where the title breaks.
  allSeen: (
    <>
      카드를 <span className="inline-block">모두 봤어요!</span>
    </>
  ),
  // Two lines at every width. The size is the other titles' where the longer line fits, and what
  // fits it where the card is narrower.
  noteSeen: (
    <span className="block text-[length:min(var(--text-hero-title),13cqi)] leading-tight">
      <span className="block">이 노트의 카드를</span> <span className="block">모두 봤어요!</span>
    </span>
  ),
};

/**
 * The day the next review comes, of [note]'s cards where it is given, read once the answers are
 * [saved]; null until then.
 */
function useNextReview(wanted: boolean, saved: boolean, note?: string): string | null {
  const [next, setNext] = useState<string | null>(null);
  useEffect(() => {
    if (!wanted || !saved) return;
    let shown = true;
    readNextReview(note).then(
      (read) => {
        if (shown) setNext(read);
      },
      // The card says nothing of a day it cannot read.
      () => undefined,
    );
    return () => {
      shown = false;
    };
  }, [wanted, saved, note]);
  return next;
}

/**
 * A card that fills the current card's place and what the screen has left under it: [title] over
 * [line] in the middle of the room above its actions, which sit at its foot. The happy mascot peeks
 * over its top, both rising as they show unless motion is reduced, but for a backlog's stop. Its
 * button takes the focus as it shows, ringed only for a [keyboard] user.
 *
 * With cards [left], today's goal met or a backlog's due cards all answered: "이어서 학습하기",
 * which [goOn] takes, and "오늘은 여기까지", which leaves for 홈 through [enough]. With none, the day
 * the next review comes, of [note] alone where only it ran out, read once the answers are [saved]
 * and left out where it cannot be, and "완료", which is [done]. The card stays as it is changed from one to the other.
 */
export function EndCard({
  stop,
  left,
  saved,
  note,
  keyboard,
  goOn,
  enough,
  done,
}: {
  stop: keyof typeof titles;
  left: boolean;
  saved: boolean;
  note?: string;
  keyboard: RefObject<boolean>;
  goOn: () => void;
  enough: (event: MouseEvent<HTMLAnchorElement>) => void;
  done: () => void;
}) {
  const id = useId();
  const next = useNextReview(!left, saved, note);
  const button = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    const focused = button.current;
    if (!focused) return;
    // A browser rings a focus a script moves by rules of its own, so the ring is taken off here
    // until a key is pressed.
    if (!keyboard.current) focused.dataset.quiet = "";
    focused.focus();
    const ring = () => {
      delete focused.dataset.quiet;
    };
    window.addEventListener("keydown", ring);
    return () => {
      window.removeEventListener("keydown", ring);
    };
  }, [keyboard]);
  const mascot = stop !== "cleared";
  const line = left ? "원하면 이어서 학습할 수 있어요" : next && `다음 복습은 ${next}이에요`;
  return (
    <section
      aria-labelledby={`${id}-title`}
      // With the grid's 20 above, the mascot's room is the drawing's 92 under the previous card.
      className={`relative flex w-full flex-col ${mascot ? "mt-18" : ""}`}
    >
      {mascot && (
        <span
          aria-hidden
          className="absolute -top-21.5 left-1/2 -ml-18.5 motion-safe:transition-transform motion-safe:delay-400 motion-safe:duration-400 motion-safe:starting:translate-y-23"
        >
          <Mascot expression="happy" className="size-37" />
        </span>
      )}
      <div
        // 완료 alone stands as far from the foot as on the phone.
        className={`relative flex flex-1 flex-col items-center rounded-card bg-surface px-5 pt-8 ${left ? "pb-3" : "pb-5"} text-center break-keep shadow-row motion-safe:transition motion-safe:duration-500 motion-safe:starting:translate-y-24 motion-safe:starting:opacity-0`}
      >
        <div className="flex flex-1 flex-col items-center justify-center gap-2 self-stretch">
          <h2
            id={`${id}-title`}
            className="@container w-full font-display text-hero-title text-balance"
          >
            {titles[stop]}
          </h2>
          <p id={`${id}-line`} className="min-h-6 text-lead text-balance text-ink-2">
            {line}
          </p>
        </div>
        <div className="mt-5 flex w-full flex-col gap-1">
          <button
            ref={button}
            type="button"
            onClick={left ? goOn : done}
            aria-describedby={`${id}-title ${id}-line`}
            className={`${buttonClass("primary", "cta")} data-quiet:focus-visible:outline-0!`}
          >
            {left ? "이어서 학습하기" : "완료"}
          </button>
          {left && (
            <Link href="/" onClick={enough} className={buttonClass("aside", "aside")}>
              오늘은 여기까지
            </Link>
          )}
        </div>
      </div>
    </section>
  );
}
