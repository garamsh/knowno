"use client";

import { type KeyboardEvent, useEffect, useRef } from "react";

import { AppIcon } from "@/design/app-icon";

import { nearestStudyMinutes, nextStop, studyMinutesWords } from "../study-minutes";
import { maxStudyMinutes, minStudyMinutes } from "../time-goal";

/** How long − or + is held before it goes on by itself, and how often it then steps. */
const holdAfter = 450;
const stepEvery = 130;

const quick = [10, 30, 60, 120];

/** The large figures of the time, smaller on the narrowest phones, where − and + need the room. */
const figureSize = "text-hero-words leading-14 max-[22.5rem]:text-previous-front";

/** What the two typed fields hold. */
export type Typed = { hours: string; minutes: string };

/** The time the fields stand for: the nearest one that can be kept. */
export function typedMinutes({ hours, minutes }: Typed): number {
  return nearestStudyMinutes(Number(hours) * 60 + Number(minutes));
}

/**
 * The time in large figures between − and +, over the times often picked. − and + go on while held,
 * and the arrow keys do what they do. A press on the figures types the time instead, [typed]
 * holding what the fields do until it is put in.
 */
export function TimePicker({
  minutes,
  typed,
  pick,
  type,
  disabled,
}: {
  minutes: number;
  typed: Typed | null;
  /** Keeps [minutes] as the time, ending any typing. */
  pick: (minutes: number) => void;
  type: (typed: Typed | null) => void;
  disabled: boolean;
}) {
  const hold = useRef<ReturnType<typeof setTimeout>>(undefined);
  const held = useRef(false);
  const figure = useRef<HTMLButtonElement>(null);
  const hoursField = useRef<HTMLInputElement>(null);
  const minutesField = useRef<HTMLInputElement>(null);
  /** Set where the keyboard ends the typing, which takes the focus back to the figures. */
  const back = useRef(false);
  const shown = typed ? typedMinutes(typed) : minutes;
  const at = useRef(shown);
  useEffect(() => {
    at.current = shown;
  }, [shown]);
  const release = () => {
    clearTimeout(hold.current);
  };
  useEffect(() => release, []);
  const typing = typed !== null;
  useEffect(() => {
    if (!typing) return;
    (at.current < 60 ? minutesField : hoursField).current?.focus();
  }, [typing]);
  useEffect(() => {
    if (typing || !back.current) return;
    back.current = false;
    figure.current?.focus();
  }, [typing]);

  const step = (by: 1 | -1) => {
    const next = nextStop(at.current, by);
    if (next === at.current) return false;
    at.current = next;
    pick(next);
    return true;
  };
  const stepButton = (by: 1 | -1) => {
    const end = by > 0 ? shown >= maxStudyMinutes : shown <= minStudyMinutes;
    const again = () => {
      held.current = true;
      if (step(by)) hold.current = setTimeout(again, stepEvery);
    };
    return (
      <button
        type="button"
        aria-label={by > 0 ? "늘리기" : "줄이기"}
        // Not `disabled`, which would drop the focus of the press that reaches the end.
        aria-disabled={end || disabled}
        onPointerDown={() => {
          held.current = false;
          release();
          if (!disabled) hold.current = setTimeout(again, holdAfter);
        }}
        onPointerUp={release}
        onPointerLeave={release}
        onPointerCancel={release}
        onContextMenu={(event) => {
          event.preventDefault();
        }}
        onClick={() => {
          if (!held.current && !disabled) step(by);
          held.current = false;
        }}
        className={`${by > 0 ? "order-3" : "order-1"} pressable flex size-14 shrink-0 touch-manipulation items-center justify-center rounded-button bg-brand-tint text-accent select-none [--edge:0px] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink aria-disabled:opacity-40 @max-[6.8em]:flex-1`}
      >
        <AppIcon name={by > 0 ? "plus" : "minus"} oneColour className="size-6" />
      </button>
    );
  };
  const onArrow = (event: KeyboardEvent) => {
    if (disabled || typing) return;
    const by =
      event.key === "ArrowUp" || event.key === "ArrowRight"
        ? 1
        : event.key === "ArrowDown" || event.key === "ArrowLeft"
          ? -1
          : null;
    if (by === null) return;
    event.preventDefault();
    step(by);
  };

  const field = (name: "hours" | "minutes", label: string, ref: typeof hoursField) => (
    <span className="flex items-baseline gap-0.5">
      <input
        ref={ref}
        aria-label={label}
        inputMode="numeric"
        maxLength={2}
        disabled={disabled}
        value={typed?.[name] ?? ""}
        onFocus={(event) => {
          event.target.select();
        }}
        onChange={(event) => {
          if (typed) type({ ...typed, [name]: event.target.value.replace(/\D/g, "") });
        }}
        className="h-12 w-14 rounded-field bg-brand-tint text-center font-display text-figure text-ink tabular-nums focus-visible:outline-2 focus-visible:outline-primary max-[22.5rem]:w-11"
      />
      {label}
    </span>
  );

  const hours = Math.floor(shown / 60);
  const rest = shown % 60;
  // Its width is read in the large figures' size, so larger text gives − and + their own row.
  return (
    <div className="@container text-figure">
      <div className="flex flex-col gap-4 rounded-row bg-surface p-3.5 font-sans text-body max-[22.5rem]:gap-2.5 max-[22.5rem]:px-2.5 max-[22.5rem]:pt-3 max-[22.5rem]:pb-2.5">
        <div
          onKeyDown={onArrow}
          className="flex flex-wrap items-center justify-between gap-x-1 gap-y-2.5"
        >
          {stepButton(-1)}
          <div className="order-2 flex min-w-0 flex-1 justify-center @max-[6.8em]:-order-1 @max-[6.8em]:basis-full">
            {typed ? (
              <div
                className="flex items-baseline gap-2 font-display text-headline text-ink max-[22.5rem]:gap-1 max-[22.5rem]:text-(length:--text-label)"
                onKeyDown={(event) => {
                  if (event.key === "Escape") {
                    // Not the sheet's Escape, which would close it.
                    event.preventDefault();
                    event.stopPropagation();
                    type(null);
                    back.current = true;
                  }
                  if (event.key !== "Enter") return;
                  event.preventDefault();
                  if (event.target === hoursField.current) minutesField.current?.focus();
                  else {
                    pick(typedMinutes(typed));
                    back.current = true;
                  }
                }}
                onBlur={(event) => {
                  if (!event.currentTarget.contains(event.relatedTarget)) pick(typedMinutes(typed));
                }}
              >
                {field("hours", "시간", hoursField)}
                {field("minutes", "분", minutesField)}
              </div>
            ) : (
              <button
                ref={figure}
                type="button"
                disabled={disabled}
                aria-label={`${studyMinutesWords(shown)}, 직접 쓰기`}
                onClick={() => {
                  type({ hours: String(hours), minutes: String(rest) });
                }}
                className="flex min-h-14 w-full cursor-pointer items-baseline justify-center gap-2 rounded-chip pt-1 font-display text-headline whitespace-nowrap text-ink tabular-nums focus-visible:outline-2 focus-visible:outline-ink max-[22.5rem]:gap-1.5 max-[22.5rem]:text-(length:--text-label)"
              >
                {hours > 0 && (
                  <span className="flex items-baseline gap-0.5">
                    <span className={figureSize}>{hours}</span>시간
                  </span>
                )}
                {(rest > 0 || hours === 0) && (
                  <span className="flex items-baseline gap-0.5">
                    <span className={figureSize}>{rest}</span>분
                  </span>
                )}
              </button>
            )}
          </div>
          {stepButton(1)}
        </div>
        <div className="grid grid-cols-4 gap-2 max-[22.5rem]:gap-1.5 @max-[5.5em]:grid-cols-2">
          {quick.map((time) => (
            <button
              key={time}
              type="button"
              disabled={disabled}
              aria-pressed={shown === time}
              onClick={() => {
                pick(time);
              }}
              className="min-h-12 cursor-pointer rounded-chip border-2 border-outline text-body-strong break-keep text-ink focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink aria-pressed:border-primary aria-pressed:bg-primary aria-pressed:text-on-primary"
            >
              {studyMinutesWords(time)}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
