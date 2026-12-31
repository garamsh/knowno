"use client";

import Link from "next/link";
import { type MouseEvent, useEffect, useId, useRef, useState } from "react";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";

import { readNextReview } from "../read-next-review";

/** The titles of the two stops a session goes on from. */
const titles = { reached: "오늘 목표 달성!", cleared: "밀린 카드 다 봤어요!" };

/**
 * A card in the current card's place, [title] over [line], and its actions, [children]. With
 * [mascot], the happy mascot peeks over its top, both rising as they show unless motion is reduced.
 */
function Card({
  title,
  line,
  mascot = false,
  children,
}: {
  title: string;
  line: string | null;
  mascot?: boolean;
  children: (describedBy: string) => React.ReactNode;
}) {
  const id = useId();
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
          {title}
        </h2>
        <p id={`${id}-line`} className="min-h-6 text-body text-balance">
          {line}
        </p>
        <div className="mt-5 flex w-full flex-col gap-1">{children(`${id}-title ${id}-line`)}</div>
      </div>
    </section>
  );
}

/**
 * Today's goal met, or a backlogged day's due cards all answered: "이어서 학습하기", which [goOn]
 * takes, and "오늘은 여기까지", which leaves for 홈 through [enough].
 */
export function StopCard({
  stop,
  goOn,
  enough,
}: {
  stop: "reached" | "cleared";
  goOn: () => void;
  enough: (event: MouseEvent<HTMLAnchorElement>) => void;
}) {
  const button = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    button.current?.focus();
  }, []);
  return (
    <Card title={titles[stop]} line="원하면 이어서 학습할 수 있어요" mascot={stop === "reached"}>
      {(describedBy) => (
        <>
          <button
            ref={button}
            type="button"
            onClick={goOn}
            aria-describedby={describedBy}
            className={buttonClass("primary", "cta")}
          >
            이어서 학습하기
          </button>
          <Link href="/" onClick={enough} className={buttonClass("text")}>
            오늘은 여기까지
          </Link>
        </>
      )}
    </Card>
  );
}

/**
 * No card left to study, with the day the next review comes, read once the answers are [saved] and
 * left out where it cannot be; "완료" is [done].
 */
export function AllSeenCard({ saved, done }: { saved: boolean; done: () => void }) {
  const [next, setNext] = useState<string | null>(null);
  useEffect(() => {
    if (!saved) return;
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
  }, [saved]);
  const button = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    button.current?.focus();
  }, []);
  return (
    <Card title="카드를 모두 봤어요!" line={next && `다음 복습은 ${next}이에요`}>
      {(describedBy) => (
        <button
          ref={button}
          type="button"
          onClick={done}
          aria-describedby={describedBy}
          className={buttonClass("primary", "cta")}
        >
          완료
        </button>
      )}
    </Card>
  );
}
