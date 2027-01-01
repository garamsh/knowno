"use client";

import { useState } from "react";

import type { DeckId } from "@/features/decks";
import { AppIcon } from "@/design/app-icon";
import { useFragmentArrival } from "@/design/use-address";

import { daysUntil, examCountdown } from "../exam-days";
import { ExamPlus } from "./exam-plus";
import { ExamSheet } from "./exam-sheet";
import type { ExamSetup } from "./exam-types";
import { format } from "./month-grid";

/** The sheet, or for an account without 플러스 what it is shown instead. */
export function ExamOpen(props: { setup: ExamSetup; adding?: DeckId; close: () => void }) {
  return props.setup.plus ? <ExamSheet {...props} /> : <ExamPlus close={props.close} />;
}

/**
 * The line over the note list: "시험 모드" while it is off, and how far off the exam is, its date
 * and how many notes it covers while it is on. A press opens the sheet.
 */
export function ExamRow({ setup }: { setup: ExamSetup }) {
  const [open, setOpen] = useState(false);
  const { exam, today, notes } = setup;
  const count = exam ? notes.filter((note) => exam.deckIds.includes(note.id)).length : 0;
  // An exam whose notes are all gone is off.
  const on = exam && count > 0 ? exam : null;
  return (
    <>
      <ExamLine
        title={on ? examCountdown(daysUntil(today, on.date)) : undefined}
        line={
          on
            ? `${format(Date.parse(on.date), { month: "long", day: "numeric" })}, 노트 ${String(count)}개`
            : undefined
        }
        onClick={() => {
          setOpen(true);
        }}
      />
      {open && (
        <ExamOpen
          setup={{ ...setup, exam: on }}
          close={() => {
            setOpen(false);
          }}
        />
      )}
    </>
  );
}

/**
 * The row that opens exam mode, over the note list and in the sheet of the daily study time: what
 * it does, or [title] over [line] for an exam that is on.
 */
export function ExamLine({
  title = "시험 모드",
  line = "날짜에 맞춰 할 양을 정해요",
  onClick,
}: {
  title?: string;
  line?: string;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      aria-haspopup="dialog"
      onClick={onClick}
      className="pressable flex min-h-13 w-full cursor-pointer items-center gap-3 rounded-row bg-brand-tint px-4 py-3 text-left focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink"
    >
      <AppIcon name="calendar" className="size-8 shrink-0" />
      <span className="flex min-w-0 flex-1 flex-col break-keep">
        <span className="text-body-strong text-ink">{title}</span>
        <span className="text-caption text-ink-2">{line}</span>
      </span>
      <AppIcon name="chevron-right" className="size-4 shrink-0 text-ink-2" />
    </button>
  );
}

/** A note page's "시험 모드", which its menu asks for by `#exam`: the sheet with that note chosen. */
export function ExamOnArrival({ setup, deckId }: { setup: ExamSetup; deckId: DeckId }) {
  const [open, setOpen] = useState(false);
  useFragmentArrival("exam", () => {
    setOpen(true);
  });
  return (
    open && (
      <ExamOpen
        setup={setup}
        adding={deckId}
        close={() => {
          setOpen(false);
        }}
      />
    )
  );
}
