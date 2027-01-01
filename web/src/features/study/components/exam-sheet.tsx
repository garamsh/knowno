"use client";

import { useEffect, useRef, useState, useTransition } from "react";

import type { DeckId } from "@/features/decks";
import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { unreachableMessage } from "@/design/read-failure";
import { Section } from "@/design/section";
import { Sheet } from "@/design/sheet";

import { daysUntil } from "../exam-days";
import { ExamCalendar } from "./exam-calendar";
import type { ExamPlan } from "../exam-goal";
import type { ExamSetup } from "./exam-types";
import { format } from "./month-grid";

/** How far off a new exam's date stands until one is chosen. */
const startingDays = 30;

/** The days from today the server takes a date up to: two years. */
const lastDays = 730;

const day = 86_400_000;

const notSaved = "저장하지 못했어요. 다시 시도해 주세요.";

/**
 * 시험 모드: the exam's date, its notes and what the days until then ask for, over "시험 모드 켜기",
 * or, while it is on, "저장" and "시험 모드 끄기". It opens on the exam that is on, [adding] a note
 * to it, or on that note alone.
 */
export function ExamSheet({
  setup,
  adding,
  close,
}: {
  setup: ExamSetup;
  adding?: DeckId;
  close: () => void;
}) {
  const { today, notes, exam, preview, save, end } = setup;
  const now = Date.parse(today);
  const [date, setDate] = useState(
    () => exam?.date ?? new Date(now + startingDays * day).toISOString().slice(0, 10),
  );
  const [chosen, setChosen] = useState(
    () => new Set<string>([...(exam?.deckIds ?? []), ...(adding === undefined ? [] : [adding])]),
  );
  const [picking, setPicking] = useState(false);
  const [problem, setProblem] = useState("");
  const [pending, start] = useTransition();
  const field = useRef<HTMLButtonElement>(null);
  const picked = useRef(false);
  // In the list's order, and only the notes there are: a deleted one drops out.
  const deckIds = notes.filter((note) => chosen.has(note.id)).map((note) => note.id);
  const asked = `${date} ${deckIds.join(" ")}`;
  const [shown, setShown] = useState<{ asked: string; plan: ExamPlan | null } | null>(null);
  useEffect(() => {
    const [at, ...ids] = asked.split(" ").filter(Boolean) as [string, ...DeckId[]];
    if (ids.length === 0) return;
    let stale = false;
    preview(at, ids).then(
      (result) => {
        if (!stale) setShown({ asked, plan: "plan" in result ? result.plan : null });
      },
      () => {
        if (!stale) setShown({ asked, plan: null });
      },
    );
    return () => {
      stale = true;
    };
  }, [asked, preview]);
  useEffect(() => {
    if (!picking && picked.current) field.current?.focus();
  }, [picking]);
  const write = (run: () => ReturnType<ExamSetup["save"]>) => {
    setProblem("");
    start(async () => {
      try {
        const result = await run();
        if (result.saved) close();
        else setProblem(result.failure === "unreachable" ? unreachableMessage : notSaved);
      } catch {
        setProblem(notSaved);
      }
    });
  };
  const at = Date.parse(date);
  const left = daysUntil(today, date);
  const answered = deckIds.length > 0 && shown?.asked === asked ? shown : null;
  return (
    <Sheet title="시험 모드" close={close} busy={pending}>
      <div className="flex flex-col gap-5 pt-1 pb-2">
        <Section label="시험 날짜">
          {picking ? (
            <ExamCalendar
              today={now}
              last={now + lastDays * day}
              chosen={at}
              choose={(next) => {
                setDate(new Date(next).toISOString().slice(0, 10));
                picked.current = true;
                setPicking(false);
              }}
            />
          ) : (
            <button
              ref={field}
              type="button"
              aria-expanded={false}
              onClick={() => {
                setPicking(true);
              }}
              className="pressable flex min-h-field w-full flex-wrap items-center justify-between gap-x-3 rounded-field bg-surface px-4 py-3 text-left text-body text-ink focus-visible:outline-2 focus-visible:outline-ink"
            >
              <span>{format(at, { month: "long", day: "numeric", weekday: "long" })}</span>
              <span className="ml-auto flex items-center gap-2 text-muted">
                {left}일 남음
                <AppIcon name="chevron-down" className="size-4" />
              </span>
            </button>
          )}
        </Section>
        {!picking && (
          <>
            <Section label="시험에 나오는 노트">
              <ul className="divide-y divide-hairline rounded-group bg-surface px-4">
                {notes.map((note) => (
                  <li key={note.id}>
                    <label className="flex min-h-field cursor-pointer items-center gap-3 py-2">
                      <span className="min-w-0 flex-1 text-body break-words text-ink">
                        {note.name}
                      </span>
                      <span className="shrink-0 text-caption text-muted">{note.cards}장</span>
                      <input
                        type="checkbox"
                        checked={chosen.has(note.id)}
                        disabled={pending}
                        onChange={(event) => {
                          const next = new Set(chosen);
                          if (event.target.checked) next.add(note.id);
                          else next.delete(note.id);
                          setChosen(next);
                        }}
                        className="peer sr-only"
                      />
                      <span
                        aria-hidden
                        className="flex size-6 shrink-0 items-center justify-center rounded-full border-2 border-outline text-transparent peer-checked:border-primary peer-checked:bg-primary peer-checked:text-on-primary peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-ink"
                      >
                        <AppIcon name="check" oneColour className="size-4" />
                      </span>
                    </label>
                  </li>
                ))}
              </ul>
            </Section>
            <div className="flex flex-col gap-3">
              <div aria-live="polite" className="text-center break-keep empty:hidden">
                {answered &&
                  (answered.plan ? (
                    <Estimate plan={answered.plan} />
                  ) : (
                    <p className="text-secondary text-muted">하루 분량을 셈하지 못했어요</p>
                  ))}
              </div>
              {problem && (
                <p role="alert" className="text-caption text-dont-know-text">
                  {problem}
                </p>
              )}
              <button
                type="button"
                disabled={pending || deckIds.length === 0}
                onClick={() => {
                  write(() => save(date, deckIds));
                }}
                className={`${buttonClass("primary", "cta")} w-full`}
              >
                {exam ? "저장" : "시험 모드 켜기"}
              </button>
              {exam && (
                <button
                  type="button"
                  disabled={pending}
                  onClick={() => {
                    write(end);
                  }}
                  className={`${buttonClass("text", "header")} self-center`}
                >
                  시험 모드 끄기
                </button>
              )}
            </div>
          </>
        )}
      </div>
    </Sheet>
  );
}

/** What a day asks for, or, where the days are too few, how far it gets. */
function Estimate({ plan }: { plan: ExamPlan }) {
  if (!plan.shortOfTime) {
    return (
      <>
        <p className="font-display text-headline text-ink">
          하루 평균 약 {plan.perDay}장, 약 {plan.minutes}분
        </p>
        <p className="text-secondary text-muted">시험 날 기억나도록 나눴어요</p>
      </>
    );
  }
  return (
    <>
      <p className="font-display text-headline text-ink">하루 {plan.perDay}장씩 하면</p>
      <p className="text-body text-muted">
        {plan.total}장 중 약 {plan.covers}장을 볼 수 있어요
      </p>
      <p className="text-caption text-muted">모두 보려면 하루 평균 약 {plan.perDayForAll}장</p>
    </>
  );
}
