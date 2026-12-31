"use client";

import Link from "next/link";
import type { MouseEvent, Ref } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";

import type { SessionView } from "../session";
import { Hint } from "./key-hint";
import { coachAnnouncement, type CoachStep } from "./study-coach";

/**
 * The study screen's top bar: the close, which [close] takes; the day's progress of [view] towards
 * today's goal, and once it is reached, or on a day with none, the cards studied today on a full
 * bar; "단축키", which [openHelp]s; and the live region announcing the coach's steps.
 */
export function StudyHeader({
  back,
  close,
  closeLink,
  view,
  helpButton,
  openHelp,
  coach,
  touch,
}: {
  back: string;
  close: (event: MouseEvent<HTMLAnchorElement>) => void;
  closeLink: Ref<HTMLAnchorElement>;
  view: SessionView;
  helpButton: Ref<HTMLButtonElement>;
  openHelp: () => void;
  coach: CoachStep | null;
  touch: boolean;
}) {
  const { studied, target } = view;
  const toward = studied < target;
  return (
    // The phone's top bar (study_screen.dart's _TopBar), 64 high: the close's 24 icon 18 from the
    // screen's edge and 14 before the bar, in a 48 tap target that reaches 12 past it.
    <header className="-ml-3.5 flex min-h-16 items-center gap-3.5">
      <Link
        ref={closeLink}
        href={back}
        onClick={close}
        aria-label="그만하기"
        aria-keyshortcuts="Escape"
        title="그만하기 (Esc)"
        className="pressable -mr-3 flex size-12 shrink-0 items-center justify-center rounded-full text-ink focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink"
      >
        <AppIcon name="close" />
      </Link>
      <div className="flex flex-1 items-center gap-3.5">
        {view.kind !== "empty" && (
          <>
            <div
              role="progressbar"
              aria-label="진행"
              aria-valuemin={0}
              aria-valuemax={toward ? target : 1}
              aria-valuenow={toward ? studied : 1}
              aria-valuetext={
                toward ? `${String(target)}장 중 ${String(studied)}장` : `오늘 ${String(studied)}장`
              }
              className="h-3 flex-1 overflow-hidden rounded-full bg-hairline"
            >
              <div
                className="h-full rounded-full bg-accent motion-safe:transition-[width]"
                style={{ width: `${String(toward ? (100 * studied) / target : 100)}%` }}
              />
            </div>
            <span aria-hidden className="text-count whitespace-nowrap text-ink tabular-nums">
              {toward ? (
                <>
                  <b className="font-extrabold">{studied}</b> / {target}장
                </>
              ) : (
                <>
                  오늘 <b className="font-extrabold">{studied}</b>장
                </>
              )}
            </span>
          </>
        )}
      </div>
      <button
        ref={helpButton}
        type="button"
        onClick={openHelp}
        aria-keyshortcuts="?"
        className={`${buttonClass("text", "header")} hidden lg:flex`}
      >
        단축키 <Hint>?</Hint>
      </button>
      {/* Mounted empty, so the coach's steps are announced as they show. */}
      <p aria-live="polite" className="sr-only">
        {coach ? coachAnnouncement(coach, touch) : ""}
      </p>
    </header>
  );
}
