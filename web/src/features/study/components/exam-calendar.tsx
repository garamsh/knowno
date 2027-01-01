"use client";

import { useEffect, useRef, useState } from "react";

import { format, MonthGrid, monthStart } from "./month-grid";

/**
 * The calendar the exam's date is chosen from, Sunday first: today and the days before it cannot
 * be chosen, nor a day past [last]. It takes the focus on [chosen] as it opens.
 */
export function ExamCalendar({
  today,
  last,
  chosen,
  choose,
}: {
  today: number;
  last: number;
  chosen: number;
  choose: (date: number) => void;
}) {
  const [month, setMonth] = useState(() => monthStart(Math.max(chosen, today)));
  const opened = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    opened.current?.focus();
  }, []);
  return (
    <div className="rounded-card bg-surface p-3">
      <MonthGrid
        month={month}
        weekStart={0}
        chevrons
        back={month > monthStart(today)}
        forward={month < monthStart(last)}
        turn={(by) => {
          setMonth(monthStart(month, by));
        }}
        date={(date) => (
          <button
            ref={date === chosen ? opened : undefined}
            type="button"
            aria-label={format(date, { month: "long", day: "numeric", weekday: "long" })}
            aria-pressed={date === chosen}
            disabled={date <= today || date > last}
            onClick={() => {
              choose(date);
            }}
            className={`aspect-square min-h-tap-target cursor-pointer rounded-button text-body outline-offset-2 focus-visible:outline-2 disabled:cursor-default disabled:text-muted disabled:opacity-60 ${
              date === chosen ? "bg-accent text-surface" : "text-ink"
            }`}
          >
            {new Date(date).getUTCDate()}
          </button>
        )}
      />
    </div>
  );
}
