"use client";

import { type ReactNode, useEffect, useState, useTransition } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";
import { unreachableMessage } from "@/design/read-failure";
import { Sheet } from "@/design/sheet";

import { daysUntil, examCountdown } from "../exam-days";
import type { ExamPlan } from "../exam-goal";
import { studyMinutesWords } from "../study-minutes";
import type { TimePreview } from "../time-goal";
import { ExamButton } from "./exam-button";
import { ExamOpen } from "./exam-entry";
import type { ExamSetup } from "./exam-types";
import { format } from "./month-grid";
import { TimePicker, type Typed, typedMinutes } from "./time-picker";

const notSaved = "저장하지 못했어요. 다시 시도해 주세요.";

/** What a time gets through: about how many cards, and whether they are all there are. */
export type PreviewOfTime = (minutes: number) => TimePreview;

type Written = Awaited<ReturnType<ExamSetup["save"]>>;

/**
 * 하루 학습 시간: the time picked and about how many cards it gets through, kept only by "저장",
 * over the way to 시험 모드. While an exam is on, how far off it is and what its day asks stand in
 * the time's place, and going back to a time asks first to turn it off.
 */
export function StudyTimeSheet({
  minutes,
  started,
  preview,
  exam,
  save,
  close,
}: {
  /** The time kept, or the one that stands where none was picked. */
  minutes: number;
  /** Whether a card was answered today, which keeps a new time for tomorrow. */
  started: boolean;
  /** Null while an exam counts the day, where no time is picked. */
  preview: PreviewOfTime | null;
  /** What 시험 모드's button and sheet are drawn from, an exam that is on with it. */
  exam: ExamSetup;
  save: (minutes: number) => Promise<Written>;
  close: () => void;
}) {
  const [picked, setPicked] = useState(minutes);
  const [typed, setTyped] = useState<Typed | null>(null);
  const [opened, setOpened] = useState(false);
  const [asking, setAsking] = useState(false);
  const [problem, setProblem] = useState("");
  const [pending, start] = useTransition();
  const shown = typed ? typedMinutes(typed) : picked;
  const through = preview?.(shown);
  const count =
    through &&
    (through.all
      ? `오늘 볼 카드 ${String(through.cards)}장 모두`
      : `약 ${String(through.cards)}장`);

  const write = (run: () => Promise<Written>, done: () => void) => {
    setProblem("");
    start(async () => {
      try {
        const result = await run();
        if (result.saved) done();
        else setProblem(result.failure === "unreachable" ? unreachableMessage : notSaved);
      } catch {
        setProblem(notSaved);
      }
    });
  };
  const alert = problem && (
    <p role="alert" className="text-center text-caption break-keep text-dont-know-text">
      {problem}
    </p>
  );

  return (
    <>
      <Sheet title="하루 학습 시간" close={close} busy={pending} compact covered={asking}>
        <div className="flex flex-col gap-3.5 pt-1 pb-1 low:gap-2.5">
          {exam.exam ? (
            <>
              <ExamSummary setup={exam} />
              <ExamButton
                line={`${format(Date.parse(exam.exam.date), { month: "long", day: "numeric" })}, 노트 ${String(exam.exam.deckIds.length)}개`}
                day={new Date(exam.exam.date).getUTCDate()}
                plus={exam.plus}
                onClick={() => {
                  setOpened(true);
                }}
              />
              <Row
                onClick={() => {
                  setProblem("");
                  setAsking(true);
                }}
              >
                시간으로 맞추기
              </Row>
            </>
          ) : (
            <>
              <TimePicker
                minutes={picked}
                typed={typed}
                pick={(next) => {
                  setPicked(next);
                  setTyped(null);
                }}
                type={setTyped}
                disabled={pending}
              />
              <div className="text-center break-keep low:-mt-0.5">
                <p className="text-(length:--text-headline) leading-7 font-extrabold text-ink tabular-nums">
                  {count}
                </p>
                {started && <p className="text-body text-muted">바꾼 시간은 내일부터예요</p>}
              </div>
              <p aria-live="polite" className="sr-only">
                {`${studyMinutesWords(shown)}, ${count ?? ""}`}
              </p>
              <ExamButton
                line="날짜에 맞춰 할 양을 정해요"
                plus={exam.plus}
                onClick={() => {
                  setOpened(true);
                }}
              />
              {alert}
              <button
                type="button"
                disabled={pending}
                onClick={() => {
                  write(() => save(shown), close);
                }}
                className={`${buttonClass("primary", "cta")} mb-1 w-full low:min-h-14.5`}
              >
                저장
              </button>
            </>
          )}
        </div>
        {opened && (
          <ExamOpen
            setup={exam}
            close={() => {
              setOpened(false);
            }}
          />
        )}
      </Sheet>
      {/* Beside the sheet, which is out of sight while this asks, and back once it is cancelled. */}
      {asking && (
        <Confirm
          title="시험 모드를 끌까요?"
          consequence={`하루 ${studyMinutesWords(minutes)}으로 바뀌어요`}
          confirmLabel="끄기"
          destructive={false}
          larger
          pending={pending}
          onConfirm={() => {
            write(exam.end, () => {
              setAsking(false);
            });
          }}
          close={() => {
            setAsking(false);
          }}
        >
          {alert}
        </Confirm>
      )}
    </>
  );
}

/** A row of the sheet that opens something else. */
function Row({ onClick, children }: { onClick: () => void; children: ReactNode }) {
  return (
    <button
      type="button"
      aria-haspopup="dialog"
      onClick={onClick}
      className="pressable flex min-h-14 w-full low:min-h-12.5 cursor-pointer items-center gap-3 rounded-row bg-surface px-4 text-left text-body break-keep text-ink [--edge:0px] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink"
    >
      <span className="flex-1">{children}</span>
      <AppIcon name="chevron-right" className="size-4 shrink-0 text-muted" />
    </button>
  );
}

/** How far off the exam is, and about how many cards a day it asks for, once told. */
function ExamSummary({ setup }: { setup: ExamSetup }) {
  const { exam, today, preview } = setup;
  const [plan, setPlan] = useState<ExamPlan | null>(null);
  useEffect(() => {
    if (!exam) return;
    let stale = false;
    preview(exam.date, exam.deckIds).then(
      (result) => {
        if (!stale && "plan" in result) setPlan(result.plan);
      },
      () => undefined,
    );
    return () => {
      stale = true;
    };
  }, [exam, preview]);
  if (!exam) return null;
  const daysLeft = daysUntil(today, exam.date);
  return (
    <div className="rounded-row bg-surface px-4 py-7 text-center break-keep">
      <p className="font-display text-title text-ink">{examCountdown(daysLeft)}</p>
      <p className="min-h-6 text-body text-muted">{plan && cardsADay(plan, daysLeft)}</p>
    </div>
  );
}

/** The exam card's second line. The exam's day has no days to average over. */
function cardsADay({ perDay, shortOfTime }: ExamPlan, daysLeft: number): string {
  if (daysLeft <= 0) return `약 ${String(perDay)}장`;
  if (shortOfTime) return `하루 ${String(perDay)}장씩`;
  return `하루 평균 약 ${String(perDay)}장`;
}
