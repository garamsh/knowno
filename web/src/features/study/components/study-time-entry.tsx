"use client";

import { type ReactNode, useState } from "react";
import { createPortal } from "react-dom";

import { AppIcon } from "@/design/app-icon";
import { sceneClear } from "@/design/home-scene-clear";
import { settingsRowClass } from "@/design/settings-list";

import { daysUntil, examCountdown } from "../exam-days";
import { studyMinutesWords } from "../study-minutes";
import { type TimeBasis, timePreviewOf } from "../time-goal";
import type { ExamSetup } from "./exam-types";
import { StudyTimeSheet } from "./study-time-sheet";

/** What the ways into 하루 학습 시간 are drawn from, for an account its day is counted for. */
export type StudyTime = {
  /** The time kept, or the one that stands where none was picked. */
  minutes: number;
  /** Whether a card was answered today. */
  started: boolean;
  /** What a picked time would count the day from, null while an exam counts it. */
  basis: TimeBasis | null;
  exam: ExamSetup;
  save: (minutes: number) => ReturnType<ExamSetup["save"]>;
};

/** 홈's button to the sheet, over its words, saying [label]: "오늘의 목표" over the day's goal. */
export function StudyTimeGoal({
  time,
  label,
  raised = false,
}: {
  time: StudyTime;
  label: string;
  /** Drawn further up from the words, in a layout no taller. */
  raised?: boolean;
}) {
  return (
    <Opener time={time}>
      {(open) => (
        <button
          {...sceneClear}
          type="button"
          aria-haspopup="dialog"
          onClick={open}
          className={`pressable relative ${raised ? "-top-2" : ""} mb-1.5 flex cursor-pointer items-center gap-1 rounded-full bg-hero-button py-1 pr-2.5 pl-3.5 text-label text-on-hero-button shadow-[0_var(--spacing-edge-row)_0_var(--color-on-hero-edge)] [--edge:var(--spacing-edge-row)] before:absolute before:inset-x-0 before:-inset-y-2 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-on-hero low:mb-2.5`}
        >
          {label}
          <AppIcon name="chevron-down" className="size-4" />
        </button>
      )}
    </Opener>
  );
}

/** 설정's row of the time, which opens the sheet. */
export function StudyTimeRow({ time }: { time: StudyTime }) {
  const { exam: on, today } = time.exam;
  return (
    <Opener time={time}>
      {(open) => (
        <button
          type="button"
          aria-haspopup="dialog"
          onClick={open}
          className={`pressable cursor-pointer ${settingsRowClass}`}
        >
          <span className="min-w-0 flex-1 break-keep">하루 학습 시간</span>{" "}
          <span className="text-muted">
            {on ? examCountdown(daysUntil(today, on.date)) : studyMinutesWords(time.minutes)}
          </span>
          <AppIcon name="chevron-right" className="size-4 text-muted" />
        </button>
      )}
    </Opener>
  );
}

/** [children] given the way to open the sheet, which is drawn in the page's body while open. */
function Opener({
  time,
  children,
}: {
  time: StudyTime;
  children: (open: () => void) => ReactNode;
}) {
  const [opened, setOpened] = useState(false);
  const { basis } = time;
  return (
    <>
      {children(() => {
        setOpened(true);
      })}
      {opened &&
        // Out of the sky and the group, whose colours and alignment the sheet does not take.
        createPortal(
          <StudyTimeSheet
            minutes={time.minutes}
            started={time.started}
            preview={basis && ((minutes) => timePreviewOf(minutes, basis))}
            exam={time.exam}
            save={time.save}
            close={() => {
              setOpened(false);
            }}
          />,
          document.body,
        )}
    </>
  );
}
