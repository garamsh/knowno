import { type CSSProperties, useId } from "react";

import { FittedLine } from "@/design/fitted-line";
import { grassClear, grassDays } from "@/design/home-grass-clear";
import type { DayState } from "../study-days";

/** A study day's calendar date, at midnight UTC, and how it stands towards its goal. */
export type WeekDay = { date: number; state: DayState };

/** What a screen reader reads for the day [name] in [state]. */
function read(name: string, state: DayState): string {
  if (state === "met") return `${name}, 채움`;
  if (state === "rest") return `${name}, 볼 카드 없음`;
  if (state === "missed") return `${name}, ${name === "오늘" ? "아직 안 채움" : "안 함"}`;
  return `${name}, ${String(state.goal)}장 중 ${String(state.finished)}장`;
}

/**
 * 홈's streak on the ground, as the phone draws it: "n일 연속", the count in `streak-number`, over a
 * circle a day for the last seven study days, today's last: a day whose goal was met full with a
 * check, a day partly done filled from below as far as it was done, a day with no review a short dash, any
 * other empty, and today
 * filled in `today-mark` until it is met. Each is over its weekday, on one line shrunk to its
 * column where it is wider, today's "오늘"; the days are read as one image naming each.
 *
 * With [metFrom], how far today was done before it was just met, today fills from there, then its
 * check comes with the new count (globals.css); a screen reader reads them as they end.
 */
export function StreakDays({
  streak,
  week,
  metFrom = null,
}: {
  streak: number;
  week: WeekDay[];
  metFrom?: number | null;
}) {
  const short = new Intl.DateTimeFormat("ko-KR", { weekday: "short", timeZone: "UTC" });
  const long = new Intl.DateTimeFormat("ko-KR", { weekday: "long", timeZone: "UTC" });
  const last = week.length - 1;
  return (
    <section aria-labelledby="streak-title" className="flex w-full flex-col items-center gap-2">
      <h2 id="streak-title" {...grassClear} className="text-title">
        {metFrom === null ? (
          <span className="text-streak-number">{streak}</span>
        ) : (
          <span className="relative text-streak-number">
            <span className="met-count">{streak}</span>
            <span aria-hidden className="met-count-before absolute right-0">
              {streak - 1}
            </span>
          </span>
        )}
        일 연속
      </h2>
      <div
        {...grassDays}
        role="img"
        aria-label={week
          .map(({ date, state }, index) => read(index === last ? "오늘" : long.format(date), state))
          .join(". ")}
        className="grid w-full grid-cols-7 items-start gap-2"
      >
        {week.map(({ date, state }, index) => {
          const today = index === last;
          const from = today ? metFrom : null;
          return (
            <span key={date} aria-hidden className="flex flex-col items-center gap-1">
              {from === null ? <Day state={state} today={today} /> : <DayMeeting from={from} />}
              <FittedLine
                className={`text-center ${today ? "text-section" : "text-micro"} ${
                  today && state !== "met" ? "text-today-text" : "text-day-text"
                } ${from === null ? "" : "met-name"}`}
              >
                {today ? "오늘" : short.format(date)}
              </FittedLine>
            </span>
          );
        })}
      </div>
    </section>
  );
}

/** The radius of a day's circle to the middle of its ring, on a 28 by 28 frame. */
const inner = 12.8;

/** A day's circle, 28 across, or its column's width where that is less. */
function Day({ state, today }: { state: DayState; today: boolean }) {
  const share = typeof state === "object" ? state.finished / state.goal : 0;
  // The circle's part under the level the share reaches.
  const level = inner * (1 - 2 * share);
  const half = Math.sqrt(Math.max(0, inner * inner - level * level));
  const at = (value: number) => value.toFixed(2);
  return (
    <svg
      viewBox="-14 -14 28 28"
      className="aspect-square w-full max-w-7"
      data-day={typeof state === "object" ? "partly" : state}
      data-today={today || undefined}
    >
      {state === "met" ? (
        <Met />
      ) : (
        <>
          <circle r={inner} className="fill-day-empty" />
          {share > 0 && (
            <path
              d={`M${at(-half)} ${at(level)}A${String(inner)} ${String(inner)} 0 ${share > 0.5 ? "1" : "0"} 0 ${at(half)} ${at(level)}Z`}
              className={today ? "fill-today-mark" : "fill-day-part"}
            />
          )}
          {state === "rest" && (
            <path
              d="M-5 0H5"
              strokeWidth="2.4"
              strokeLinecap="round"
              className={today ? "stroke-today-ring" : "stroke-day-ring"}
            />
          )}
          <circle
            r={inner}
            fill="none"
            strokeWidth="2.4"
            className={today ? "stroke-today-ring" : "stroke-day-ring"}
          />
        </>
      )}
    </svg>
  );
}

/** A day met: full, with a check. */
function Met() {
  return (
    <>
      <circle r="14" className="fill-day-full" />
      <path
        d="M-5.4 .4L-1.5 4.2L5.8 -4"
        fill="none"
        strokeWidth="3"
        strokeLinecap="round"
        strokeLinejoin="round"
        className="stroke-day-check"
      />
    </>
  );
}

/** Today as it is met: its circle filling from [from], a share of it, then full with its check. */
function DayMeeting({ from }: { from: number }) {
  const clip = useId();
  const style: CSSProperties & Record<"--met-from", string> = {
    "--met-from": `${(2 * inner * (1 - from)).toFixed(2)}px`,
  };
  return (
    <svg viewBox="-14 -14 28 28" className="aspect-square w-full max-w-7" data-day="met" data-today>
      <clipPath id={clip}>
        <circle r={inner} />
      </clipPath>
      <circle r={inner} className="fill-day-empty" />
      <g clipPath={`url(#${clip})`}>
        <rect
          x={-inner}
          y={-inner}
          width={2 * inner}
          height={2 * inner}
          style={style}
          className="met-fill fill-today-mark"
        />
      </g>
      <circle r={inner} fill="none" strokeWidth="2.4" className="stroke-today-ring" />
      <g className="met-check">
        <Met />
      </g>
    </svg>
  );
}
