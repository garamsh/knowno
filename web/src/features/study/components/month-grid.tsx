"use client";

import { Fragment, type ReactNode } from "react";

import { AppIcon } from "@/design/app-icon";

const day = 86_400_000;

/** The first of the month [by] months from the one [date], at midnight UTC, is in. */
export function monthStart(date: number, by = 0): number {
  const of = new Date(date);
  return Date.UTC(of.getUTCFullYear(), of.getUTCMonth() + by, 1);
}

/** The calendar date at midnight UTC [date] names, written in Korean as [options] ask. */
export function format(date: number, options: Intl.DateTimeFormatOptions): string {
  return new Intl.DateTimeFormat("ko-KR", { ...options, timeZone: "UTC" }).format(date);
}

const turnClass =
  "pressable flex size-tap-target cursor-pointer items-center justify-center rounded-button outline-offset-2 focus-visible:outline-2 disabled:cursor-default disabled:opacity-50";

/**
 * One month's calendar: its name between "이전 달" and "다음 달", the weekdays from [weekStart]
 * (0 Sunday, 1 Monday), and each date of [month] as [date] draws it.
 */
export function MonthGrid({
  month,
  weekStart,
  back,
  forward,
  turn,
  date,
  chevrons = false,
}: {
  month: number;
  weekStart: 0 | 1;
  /** Whether there is a month to turn back or forward to. */
  back: boolean;
  forward: boolean;
  turn: (by: 1 | -1) => void;
  date: (date: number) => ReactNode;
  /** Whether the turning buttons are drawn as chevrons in place of arrows. */
  chevrons?: boolean;
}) {
  const next = monthStart(month, 1);
  const dates = Array.from({ length: (next - month) / day }, (_, index) => month + index * day);
  const blanks = (new Date(month).getUTCDay() - weekStart + 7) % 7;
  return (
    <div className="flex flex-col gap-3">
      <div className="flex items-center justify-between">
        <button
          type="button"
          aria-label="이전 달"
          disabled={!back}
          onClick={() => {
            turn(-1);
          }}
          className={turnClass}
        >
          {chevrons ? (
            <AppIcon name="chevron-down" className="size-5 rotate-90" />
          ) : (
            <AppIcon name="left" />
          )}
        </button>
        <p aria-live="polite" className="text-body-strong text-ink">
          {format(month, { year: "numeric", month: "long" })}
        </p>
        <button
          type="button"
          aria-label="다음 달"
          disabled={!forward}
          onClick={() => {
            turn(1);
          }}
          className={turnClass}
        >
          {chevrons ? (
            <AppIcon name="chevron-right" className="size-5" />
          ) : (
            <AppIcon name="right" />
          )}
        </button>
      </div>
      <div className="grid grid-cols-7 gap-1">
        {Array.from({ length: 7 }, (_, index) => (
          // 4 January 2026 is a Sunday.
          <span key={index} aria-hidden className="text-center text-caption text-ink-2">
            {format(Date.UTC(2026, 0, 4) + (index + weekStart) * day, { weekday: "short" })}
          </span>
        ))}
        {Array.from({ length: blanks }, (_, index) => (
          <span key={`blank ${String(index)}`} />
        ))}
        {dates.map((each) => (
          <Fragment key={each}>{date(each)}</Fragment>
        ))}
      </div>
    </div>
  );
}
