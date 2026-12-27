"use client";

import { ChevronRight, Minus, Plus } from "lucide-react";
import { useRouter } from "next/navigation";
import { useEffect, useRef, useState, useTransition } from "react";

import { FittedLine } from "@/design/fitted-line";
import { buttonClass } from "@/design/button";
import { Sheet } from "@/design/sheet";

import { saveDailyMinutes } from "../actions";
import { dailyMinuteStep, maxDailyMinutes, minDailyMinutes } from "../queue";
import { type MinutesPlan, minutesPreview } from "../study-time";

/**
 * The daily study minutes as the account page's row, "하루 학습 시간" with the minutes and a chevron,
 * which opens the dialog that changes them: the minutes as one large number between − and +, typed
 * in place when the number is pressed, two tiles of what they mean for the new cards by [plan], or
 * one line where none is left or the reviews fill the minutes, and "저장", after which the page is read again.
 */
export function DailyMinutes({ minutes, plan }: { minutes: number; plan: MinutesPlan }) {
  const [open, setOpen] = useState(false);
  const trigger = useRef<HTMLButtonElement>(null);
  return (
    <>
      <button
        ref={trigger}
        type="button"
        aria-label={`하루 학습 시간 ${String(minutes)}분`}
        aria-haspopup="dialog"
        onClick={() => {
          setOpen(true);
        }}
        className="pressable flex min-h-button items-center justify-between gap-3 rounded-group px-4 py-3 text-left text-body-strong text-ink focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink"
      >
        하루 학습 시간
        <span className="flex items-center gap-1 text-secondary font-normal text-ink-2">
          {minutes}분
          <ChevronRight aria-hidden className="size-5" strokeWidth={2} />
        </span>
      </button>
      {open && (
        <MinutesDialog
          minutes={minutes}
          plan={plan}
          onClose={() => {
            setOpen(false);
            trigger.current?.focus();
          }}
        />
      )}
    </>
  );
}

/**
 * The date [days] after [today], with its year from a year away, where the month and the day alone
 * would name a nearer one.
 */
function dateAfter(today: number, days: number): string {
  const date = new Date(today);
  date.setUTCDate(date.getUTCDate() + days);
  return new Intl.DateTimeFormat("ko-KR", {
    year: days < 365 ? undefined : "numeric",
    month: "long",
    day: "numeric",
    timeZone: "UTC",
  }).format(date);
}

function MinutesDialog({
  minutes: stored,
  plan,
  onClose,
}: {
  minutes: number;
  plan: MinutesPlan;
  onClose: () => void;
}) {
  const router = useRouter();
  const [chosen, setChosen] = useState(stored);
  /** The minutes as typed while the number is edited; null otherwise. */
  const [typed, setTyped] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);
  const [saving, startSaving] = useTransition();
  const number = useRef<HTMLButtonElement>(null);
  const input = useRef<HTMLInputElement>(null);
  const less = useRef<HTMLButtonElement>(null);
  const more = useRef<HTMLButtonElement>(null);
  const editing = typed !== null;
  /** Whether the number takes the focus when it is shown: on opening, and after Enter ends an edit. */
  const refocus = useRef(true);
  useEffect(() => {
    if (editing) {
      input.current?.focus();
      input.current?.select();
    } else if (refocus.current) {
      refocus.current = false;
      number.current?.focus();
    }
  }, [editing]);

  const parsed = typed !== null && /^\d+$/.test(typed) ? Number(typed) : null;
  const typedMinutes =
    parsed !== null && parsed >= minDailyMinutes && parsed <= maxDailyMinutes ? parsed : null;
  const outOfRange = typed !== null && typed !== "" && typedMinutes === null;
  // The minutes the tiles show and 저장 saves: those typed, while within the bounds, or those chosen.
  const minutes = typedMinutes ?? chosen;

  /** Ends the edit: empty keeps the minutes, in the bounds sets them, outside keeps the field. */
  const commit = () => {
    if (outOfRange) return;
    if (typedMinutes !== null) setChosen(typedMinutes);
    setTyped(null);
    setMessage(null);
  };
  /**
   * Moves the minutes by [delta] within the bounds; when that disables the step pressed, the focus
   * moves to the other, so it is never disabled under the user.
   */
  const step = (delta: number) => {
    const next = Math.min(maxDailyMinutes, Math.max(minDailyMinutes, minutes + delta));
    const pressed = delta < 0 ? less.current : more.current;
    if (
      (next === minDailyMinutes || next === maxDailyMinutes) &&
      document.activeElement === pressed
    ) {
      (delta < 0 ? more.current : less.current)?.focus();
    }
    setChosen(next);
    setTyped(null);
    setMessage(null);
  };

  const { fresh, after } = minutesPreview(plan, minutes);
  const stepClass =
    "pressable flex size-button shrink-0 items-center justify-center rounded-full border border-outline text-ink focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink disabled:opacity-40";

  return (
    <Sheet
      title="하루 학습 시간"
      description="복습을 먼저 하고, 남는 시간에 새 카드를 시작해요."
      close={onClose}
    >
      <div className="mt-4 flex flex-col gap-4">
        {/* One height for the number and its input, so the row does not move when it is typed. */}
        <div className="flex h-18 items-center justify-between gap-3">
          <button
            ref={less}
            type="button"
            aria-label="5분 줄이기"
            disabled={minutes <= minDailyMinutes}
            onClick={() => {
              step(-dailyMinuteStep);
            }}
            className={stepClass}
          >
            <Minus aria-hidden className="size-5" strokeWidth={2} />
          </button>
          {!editing ? (
            <button
              ref={number}
              type="button"
              aria-label={`하루 ${String(chosen)}분, 눌러서 직접 입력`}
              onClick={() => {
                setTyped(String(chosen));
              }}
              className="pressable flex min-h-cta min-w-0 flex-1 items-center rounded-button focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink"
            >
              <FittedLine className="text-center">
                <span className="text-figure">{chosen}</span>
                <span className="ml-1 text-headline text-ink-2">분</span>
              </FittedLine>
            </button>
          ) : (
            <span className="flex flex-1 items-baseline justify-center gap-1">
              <input
                ref={input}
                inputMode="numeric"
                pattern="[0-9]*"
                maxLength={3}
                aria-label="하루 학습 시간(분)"
                aria-invalid={outOfRange}
                aria-describedby={outOfRange ? "daily-minutes-range" : undefined}
                value={typed}
                onChange={(event) => {
                  setTyped(event.target.value.replace(/\D/g, ""));
                }}
                onKeyDown={(event) => {
                  if (event.key === "Enter") {
                    event.preventDefault();
                    refocus.current = !outOfRange;
                    commit();
                  }
                }}
                onBlur={commit}
                className={`w-28 border-b-2 bg-transparent text-center text-figure focus:outline-none ${
                  outOfRange ? "border-dont-know-text text-dont-know-text" : "border-ink text-ink"
                }`}
              />
              <span className="text-headline text-ink-2">분</span>
            </span>
          )}
          <button
            ref={more}
            type="button"
            aria-label="5분 늘리기"
            disabled={minutes >= maxDailyMinutes}
            onClick={() => {
              step(dailyMinuteStep);
            }}
            className={stepClass}
          >
            <Plus aria-hidden className="size-5" strokeWidth={2} />
          </button>
        </div>
        {outOfRange && (
          <p id="daily-minutes-range" className="text-center text-caption text-dont-know-text">
            5분에서 180분 사이로 입력해 주세요
          </p>
        )}
        <div role="status" aria-live="polite" aria-atomic="true">
          {after === null ? (
            <p className="text-center text-body break-keep text-ink-2">
              {plan.unstarted === 0
                ? "새 카드는 모두 시작했어요"
                : "이 시간은 복습으로 차서 새 카드는 시작하지 않아요"}
            </p>
          ) : (
            <div className="grid grid-cols-2 gap-2">
              <p className="flex flex-col gap-1 rounded-row bg-brand-tint p-4">
                <span className="text-caption text-ink-2">하루 새 카드</span>
                <span className="text-body-strong">약 {fresh}장</span>
              </p>
              <p className="flex flex-col gap-1 rounded-row bg-brand-tint p-4">
                <span className="text-caption text-ink-2">새 카드를 다 시작하는 날</span>
                <span className="text-body-strong">
                  {after === 0 ? "오늘" : dateAfter(plan.today, after)}
                </span>
              </p>
            </div>
          )}
        </div>
        {message && (
          <p role="alert" className="text-caption text-dont-know-text">
            {message}
          </p>
        )}
        <button
          type="button"
          // A number outside the bounds is fixed before it is saved.
          disabled={saving || outOfRange}
          onClick={() => {
            startSaving(async () => {
              const result = await saveDailyMinutes(minutes);
              if (!result.saved) {
                setMessage(result.message);
                return;
              }
              onClose();
              router.refresh();
            });
          }}
          className={buttonClass("primary", "cta")}
        >
          {saving ? "저장 중" : "저장"}
        </button>
      </div>
    </Sheet>
  );
}
