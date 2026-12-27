"use client";

import Link from "next/link";
import {
  type MouseEvent,
  type ReactNode,
  type RefObject,
  useEffect,
  useRef,
  useState,
} from "react";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { HomeGrass } from "@/design/home-grass";
import { grassClear } from "@/design/home-grass-clear";
import {
  homeGroundRoom,
  homeMascot,
  homeMascotRoom,
  homeSky,
  homeWords,
} from "@/design/home-frame";
import { HomeScene } from "@/design/home-scene";
import { sceneClear } from "@/design/home-scene-clear";
import { SkyThemeColor } from "@/design/sky-theme-color";

import { readTomorrow } from "../read-tomorrow";
import type { SessionFinish } from "../session";
import { StreakDays } from "./streak-days";

/** The title of each finish, in the lines it breaks into. */
const titles: Record<SessionFinish["kind"], ReactNode> = {
  goal: (
    <>
      오늘 목표를 <br />
      채웠어요
    </>
  ),
  decks: (
    <>
      이 노트는 <br />다 했어요
    </>
  ),
  extra: "더 공부했어요",
};

/**
 * What a session finished, on 홈's own sky and ground, as the phone draws it (ADR 0343): the day's
 * goal, its notes alone or cards past the goal, over the cards answered and their minutes; the
 * mascot on the hill, and the streak over the week, where 홈 has them; and under them what is left
 * today or, at the day's goal, what tomorrow is expected to take, read once the answers are
 * [saved] and left out where it cannot be. Where the session met the goal, today fills, its check
 * comes with the new count, the grass grows by the day, and then the lines under them show (ADR
 * 0351), once: not again where the browser goes back to this page.
 *
 * "완료", [doneLink], leaves for [back]; while other notes have cards left today, "이어서 학습"
 * beside it opens [every] in this page's place. Both go through [exit]. The primary of the two
 * takes the focus, described by the title and its line. [children], a failed save, stands over
 * them.
 */
export function FinishView({
  finish,
  saved,
  back,
  every,
  exit,
  doneLink,
  children,
}: {
  finish: SessionFinish;
  saved: boolean;
  back: string;
  every: string;
  exit: (event: MouseEvent<HTMLAnchorElement>, href: string, replace?: boolean) => void;
  doneLink: RefObject<HTMLAnchorElement | null>;
  children: ReactNode;
}) {
  const { kind, cards, timeSpentMs, days, left, metFrom } = finish;
  const goesOn = kind === "decks" && left !== null;
  const goOn = useRef<HTMLAnchorElement>(null);
  useEffect(() => {
    (goOn.current ?? doneLink.current)?.focus();
  }, [doneLink, goesOn]);

  // The router keeps a page it leaves, hidden, and its styles would start the movement over.
  const [over, setOver] = useState(false);
  useEffect(() => {
    let drawn = false;
    const frame = requestAnimationFrame(() => {
      drawn = true;
    });
    return () => {
      cancelAnimationFrame(frame);
      if (drawn) setOver(true);
    };
  }, []);
  const moves = metFrom !== null && !over;
  const grows = moves && days?.grew === true;

  const [tomorrow, setTomorrow] = useState<{ cards: number; minutes: number } | null>(null);
  const reads = kind === "goal" && saved;
  useEffect(() => {
    if (!reads) return;
    let shown = true;
    readTomorrow().then(
      (read) => {
        if (shown) setTomorrow(read);
      },
      // The page says nothing of a tomorrow it cannot read.
      () => undefined,
    );
    return () => {
      shown = false;
    };
  }, [reads]);

  const line = goesOn
    ? `약 ${String(left.minutes)}분이면 끝나요`
    : tomorrow && tomorrow.cards > 0
      ? `내일은 ${String(tomorrow.cards)}장, 약 ${String(tomorrow.minutes)}분이에요`
      : null;
  const described = "finish-title finish-summary";
  return (
    <main className="mx-auto flex min-h-dvh w-full max-w-content flex-col px-gutter lg:px-8 lg:pt-8 lg:pb-12">
      <SkyThemeColor />
      <section aria-labelledby="finish-title" className={homeSky}>
        <HomeScene grass={days?.grass ?? 0} growing={grows} />
        <div className={homeWords}>
          <h1 id="finish-title" {...sceneClear} className="font-display text-hero-title break-keep">
            {titles[kind]}
          </h1>
          <p id="finish-summary" {...sceneClear} className="mt-1 text-body-strong break-keep">
            {cards}장,{" "}
            {timeSpentMs < 60_000 ? "1분도 안" : `${String(Math.ceil(timeSpentMs / 60_000))}분`}{" "}
            걸렸어요
          </p>
        </div>
        <div className={homeMascotRoom}>
          <span {...sceneClear}>
            <Mascot expression="happy" className={homeMascot} />
          </span>
        </div>
      </section>
      {/* 홈's ground, the lines and the actions in its action's and the tab bar's place. */}
      <div className={homeGroundRoom}>
        <HomeGrass
          days={days?.grass ?? 0}
          growing={grows}
          className="-inset-x-gutter bottom-0 lg:inset-x-0"
        />
        <div className="flex min-h-[42dvh] flex-col gap-3 pr-[max(0px,calc(env(safe-area-inset-right)-var(--spacing-gutter)))] pb-[calc(1rem+env(safe-area-inset-bottom))] pl-[max(0px,calc(env(safe-area-inset-left)-var(--spacing-gutter)))] lg:mx-auto lg:min-h-[calc(42dvh-5rem)] lg:w-full lg:max-w-sm">
          <div className="flex flex-1 items-center justify-center">
            {days && (
              <StreakDays streak={days.streak} week={days.week} metFrom={over ? null : metFrom} />
            )}
          </div>
          <div
            onAnimationEnd={() => {
              setOver(true);
            }}
            className={`flex min-h-21 flex-col items-center gap-1 text-center break-keep lg:min-h-12 ${moves ? "met-line" : ""}`}
          >
            {goesOn && (
              <p {...grassClear} className="text-body-strong">
                오늘 {left.cards}장 남았어요
              </p>
            )}
            {kind === "goal" && days?.grew && (
              <p {...grassClear} className="text-body-strong">
                오늘만큼 풀이 자랐어요
              </p>
            )}
            {line !== null && (
              <p {...grassClear} className="text-label text-day-text">
                {line}
              </p>
            )}
          </div>
          {children}
          <div className="flex flex-wrap gap-3">
            <Link
              ref={doneLink}
              href={back}
              prefetch={false}
              aria-describedby={goesOn ? undefined : described}
              onClick={(event) => {
                exit(event, back);
              }}
              className={`${buttonClass(goesOn ? "secondary" : "primary", "cta")} grow`}
            >
              완료
            </Link>
            {goesOn && (
              <Link
                ref={goOn}
                href={every}
                replace
                prefetch={false}
                aria-describedby={described}
                onClick={(event) => {
                  exit(event, every, true);
                }}
                className={`${buttonClass("primary", "cta")} flex-[999_1_auto]`}
              >
                이어서 학습
              </Link>
            )}
          </div>
        </div>
      </div>
    </main>
  );
}
