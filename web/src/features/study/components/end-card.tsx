"use client";

import Link from "next/link";
import { type MouseEvent, useEffect, useId, useRef, useState } from "react";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";

import { readNextReview } from "../read-next-review";

/** The titles of the stops a session makes. */
const titles = {
  reached: "오늘 목표 달성!",
  cleared: "밀린 카드 다 봤어요!",
  allSeen: "카드를 모두 봤어요!",
};

/** The day the next review comes, read once the answers are [saved]; null until then. */
function useNextReview(wanted: boolean, saved: boolean): string | null {
  const [next, setNext] = useState<string | null>(null);
  useEffect(() => {
    if (!wanted || !saved) return;
    let shown = true;
    readNextReview().then(
      (read) => {
        if (shown) setNext(read);
      },
      // The card says nothing of a day it cannot read.
      () => undefined,
    );
    return () => {
      shown = false;
    };
  }, [wanted, saved]);
  return next;
}

/**
 * A card in the current card's place: [title] over [line], and its actions. The happy mascot peeks
 * over its top, both rising as they show unless motion is reduced, but for a backlog's stop.
 *
 * With cards [left], today's goal met or a backlog's due cards all answered: "이어서 학습하기",
 * which [goOn] takes, and "오늘은 여기까지", which leaves for 홈 through [enough]. With none, the day
 * the next review comes, read once the answers are [saved] and left out where it cannot be, and
 * "완료", which is [done]. The card stays as it is changed from one to the other.
 */
export function EndCard({
  stop,
  left,
  saved,
  goOn,
  enough,
  done,
}: {
  stop: keyof typeof titles;
  left: boolean;
  saved: boolean;
  goOn: () => void;
  enough: (event: MouseEvent<HTMLAnchorElement>) => void;
  done: () => void;
}) {
  const id = useId();
  const next = useNextReview(!left, saved);
  const button = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    button.current?.focus();
  }, []);
  const mascot = stop !== "cleared";
  const line = left ? "원하면 이어서 학습할 수 있어요" : next && `다음 복습은 ${next}이에요`;
  return (
    <section aria-labelledby={`${id}-title`} className={`relative w-full ${mascot ? "mt-23" : ""}`}>
      {mascot && (
        <span
          aria-hidden
          className="absolute -top-21.5 left-1/2 -ml-18.5 motion-safe:transition-transform motion-safe:delay-400 motion-safe:duration-400 motion-safe:starting:translate-y-23"
        >
          <Mascot expression="happy" className="size-37" />
        </span>
      )}
      <div className="relative flex flex-col items-center gap-2 rounded-card bg-surface px-5 pt-8 pb-3 text-center break-keep shadow-row motion-safe:transition motion-safe:duration-500 motion-safe:starting:translate-y-24 motion-safe:starting:opacity-0">
        <h2 id={`${id}-title`} className="font-display text-hero-title">
          {titles[stop]}
        </h2>
        <p id={`${id}-line`} className="min-h-6 text-body text-balance">
          {line}
        </p>
        <div className="mt-5 flex w-full flex-col gap-1">
          <button
            ref={button}
            type="button"
            onClick={left ? goOn : done}
            aria-describedby={`${id}-title ${id}-line`}
            className={buttonClass("primary", "cta")}
          >
            {left ? "이어서 학습하기" : "완료"}
          </button>
          {left && (
            <Link href="/" onClick={enough} className={buttonClass("text")}>
              오늘은 여기까지
            </Link>
          )}
        </div>
      </div>
    </section>
  );
}
