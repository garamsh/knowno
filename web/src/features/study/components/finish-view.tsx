"use client";

import Link from "next/link";
import { type MouseEvent, type ReactNode, type RefObject, useEffect, useState } from "react";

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

import type { SessionFinish } from "../session";
import { StreakDays } from "./streak-days";

/**
 * What a session studied, on 홈's own sky and ground, as the phone draws it (ADR 0343): the cards
 * answered and their minutes; the mascot on the hill, and the streak over the week, where 홈 has
 * them; and under them, on a day met, that the grass grew. Where the session met the goal, today
 * fills, its check comes with the new count, the grass grows by the day, and then the line shows
 * (ADR 0351), once: not again where the browser goes back to this page.
 *
 * "완료", [doneLink], leaves for [back] through [exit] and takes the focus, described by the title
 * and its line. [children], a failed save, stands over it.
 */
export function FinishView({
  finish,
  back,
  exit,
  doneLink,
  children,
}: {
  finish: SessionFinish;
  back: string;
  exit: (event: MouseEvent<HTMLAnchorElement>, href: string) => void;
  doneLink: RefObject<HTMLAnchorElement | null>;
  children: ReactNode;
}) {
  const { cards, timeSpentMs, met, days, metFrom } = finish;
  useEffect(() => {
    doneLink.current?.focus();
  }, [doneLink]);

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

  return (
    <main className="mx-auto flex min-h-dvh w-full max-w-content flex-col px-gutter lg:px-8 lg:pt-8 lg:pb-12">
      <SkyThemeColor />
      <section aria-labelledby="finish-title" className={homeSky}>
        <HomeScene grass={days?.grass ?? 0} growing={grows} />
        <div className={homeWords}>
          <h1 id="finish-title" {...sceneClear} className="font-display text-hero-title break-keep">
            {cards}장 <br />
            {met ? "공부했어요!" : "공부했어요"}
          </h1>
          <p id="finish-summary" {...sceneClear} className="mt-1 text-body-strong break-keep">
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
      {/* 홈's ground, the line and the action in its action's and the tab bar's place. */}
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
            {met && days?.grew && (
              <p {...grassClear} className="text-body-strong">
                오늘만큼 풀이 자랐어요
              </p>
            )}
          </div>
          {children}
          <Link
            ref={doneLink}
            href={back}
            prefetch={false}
            aria-describedby="finish-title finish-summary"
            onClick={(event) => {
              exit(event, back);
            }}
            className={buttonClass("primary", "cta")}
          >
            완료
          </Link>
        </div>
      </div>
    </main>
  );
}
