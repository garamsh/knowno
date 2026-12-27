import Link from "next/link";
import { type ReactNode, useId } from "react";

/**
 * The bar heading an admin page: its h1, a quiet [note] beside it such as a count, and [children],
 * the page's own controls, at its end.
 */
export function PageHeader({
  title,
  note,
  children,
}: {
  title: ReactNode;
  note?: ReactNode;
  children?: ReactNode;
}) {
  return (
    <header className="flex min-h-14 shrink-0 flex-wrap items-center gap-x-2.5 gap-y-2 border-b border-hairline px-4 py-2.5 lg:px-7">
      <h1 className="text-display break-words">{title}</h1>
      {note !== undefined && <p className="text-caption text-muted">{note}</p>}
      {children !== undefined && (
        <div className="ml-auto flex flex-wrap items-center gap-2.5">{children}</div>
      )}
    </header>
  );
}

/**
 * The space under a [PageHeader]: the page's cards, a gap apart, or, for a [list] under its
 * filters, the tighter space the design draws them in.
 */
export function PageBody({ children, list = false }: { children: ReactNode; list?: boolean }) {
  const space = list ? "gap-3.5 lg:px-6 lg:py-4.5" : "gap-4.5 lg:px-7 lg:py-5.5";
  return <div className={`flex flex-col px-4 py-4 ${space}`}>{children}</div>;
}

/**
 * A bordered surface under a heading line: its [title], [meta] beside it and [action] at its end,
 * over [children], which draw their own padding.
 */
export function Card({
  title,
  meta,
  action,
  children,
}: {
  title: string;
  meta?: ReactNode;
  action?: ReactNode;
  children: ReactNode;
}) {
  const id = useId();
  return (
    <section
      aria-labelledby={id}
      className="min-w-0 overflow-hidden rounded-lg border border-hairline bg-surface"
    >
      <div className="flex min-h-11.5 flex-wrap items-center gap-x-2.5 border-b border-hairline px-4">
        <h2 id={id} className="text-body-strong">
          {title}
        </h2>
        {meta}
        {action !== undefined && <div className="ml-auto flex items-center gap-3">{action}</div>}
      </div>
      {children}
    </section>
  );
}

/** A link at the end of a card's heading line. */
export const cardLink =
  "rounded-sm text-body font-medium text-accent focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink";

const tones = {
  neutral: "bg-hover text-ink-2",
  accent: "bg-accent/12 text-accent",
  ok: "bg-ok/10 text-ok",
  warn: "bg-warn/10 text-warn",
  bad: "bg-bad/10 text-bad",
} as const;

export type TagTone = keyof typeof tones;

/** A short state beside a name or in a column, in a [tone]. */
export function Tag({ tone = "neutral", children }: { tone?: TagTone; children: ReactNode }) {
  return (
    <span
      className={`inline-flex h-5.5 shrink-0 items-center gap-1 rounded-sm px-1.75 text-micro font-semibold whitespace-nowrap ${tones[tone]}`}
    >
      {children}
    </span>
  );
}

/** One choice of a [Segmented] or a [Tabs]: the address it opens and whether it is shown. */
export type Choice = { href: string; label: string; count?: number; current: boolean };

/**
 * Two or three ways to see the same page, side by side in one outline; a choice takes the
 * address's place and adds nothing to the history.
 */
export function Segmented({ label, choices }: { label: string; choices: readonly Choice[] }) {
  return (
    <nav aria-label={label}>
      <ul className="flex h-8.5 divide-x divide-outline overflow-hidden rounded-md border border-outline">
        {choices.map((choice) => (
          <li key={choice.href} className="flex">
            <Link
              href={choice.href}
              replace
              aria-current={choice.current ? "page" : undefined}
              className={`flex items-center px-3 whitespace-nowrap focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink ${
                choice.current ? "bg-accent/12 font-semibold text-ink" : "text-ink-2"
              }`}
            >
              {choice.label}
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}

/** A page's views, as a line of tabs under its header, scrolling across where they do not fit. */
export function Tabs({ label, choices }: { label: string; choices: readonly Choice[] }) {
  return (
    <nav aria-label={label} className="shrink-0 border-b border-hairline px-4 lg:px-7">
      <ul className="flex flex-wrap gap-x-1">
        {choices.map((choice) => (
          <li key={choice.href} className="flex h-11">
            <Link
              href={choice.href}
              aria-current={choice.current ? "page" : undefined}
              className={`flex items-center gap-1.5 border-b-2 px-3 font-medium whitespace-nowrap focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink ${
                choice.current ? "border-accent text-ink" : "border-transparent text-ink-2"
              }`}
            >
              {choice.label}
              {choice.count !== undefined && (
                <>
                  {/* The space keeps the name and its count two words to a screen reader. */}{" "}
                  <Tag>{choice.count.toLocaleString("ko-KR")}</Tag>
                </>
              )}
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}

/** How much of a whole, as a thin bar; [share] is from 0 to 1. Its figures are said beside it. */
export function Meter({ share }: { share: number }) {
  return (
    <span aria-hidden className="block h-1.5 overflow-hidden rounded-full bg-hover">
      <span
        className="block h-full rounded-full bg-accent"
        style={{ width: `${String(Math.min(Math.max(share, 0), 1) * 100)}%` }}
      />
    </span>
  );
}

/** One day of a [DayBars] chart. */
export type DayValue = { day: string; value: number };

/** The first of the round tops at or over [max]. */
function chartTop(max: number): number {
  const scale = 10 ** Math.max(0, Math.floor(Math.log10(Math.max(max, 1))) - 1);
  const top = [10, 20, 40, 50, 60, 80, 100].find((step) => step * scale >= max);
  return top === undefined ? max : top * scale;
}

/** "12.27" of "2026-12-27". */
function shortDay(day: string): string {
  return `${day.slice(5, 7)}.${day.slice(8, 10)}`;
}

/**
 * One bar a day, oldest first, the last one solid. The drawing is read through [label] and a list of
 * its values; [unit] follows each, and [quiet] draws a measure that is better low.
 */
export function DayBars({
  label,
  days,
  width,
  height,
  unit = "",
  quiet = false,
}: {
  label: string;
  days: readonly DayValue[];
  width: number;
  height: number;
  unit?: string;
  quiet?: boolean;
}) {
  const top = chartTop(Math.max(0, ...days.map((day) => day.value)));
  const scale = top * 1.1;
  const left = 38;
  const step = (width - left - 8) / Math.max(days.length, 1);
  const every = Math.ceil(days.length / 7);
  const y = (value: number) => height - 22 - ((height - 34) * value) / scale;
  return (
    <figure className="m-0">
      <svg
        aria-hidden
        viewBox={`0 0 ${String(width)} ${String(height)}`}
        className="block h-auto w-full text-micro"
      >
        {[0, top / 2, top].map((value) => (
          <g key={value}>
            <line x1={left} x2={width} y1={y(value)} y2={y(value)} className="stroke-hairline" />
            <text x={left - 8} y={y(value) + 4} textAnchor="end" className="fill-ink-2">
              {value.toLocaleString("ko-KR")}
              {unit}
            </text>
          </g>
        ))}
        {days.map((day, index) => {
          const tall = Math.max(height - 22 - y(day.value), 1);
          const x = left + index * step + step * 0.2;
          return (
            <g key={day.day}>
              <rect
                x={x}
                y={height - 22 - tall}
                width={step * 0.6}
                height={tall}
                rx={2}
                className={quiet ? "fill-quiet" : "fill-accent"}
                opacity={index === days.length - 1 ? 1 : 0.72}
              />
              {(days.length - 1 - index) % every === 0 && (
                <text x={x + step * 0.3} y={height - 5} textAnchor="middle" className="fill-ink-2">
                  {shortDay(day.day)}
                </text>
              )}
            </g>
          );
        })}
      </svg>
      <figcaption className="sr-only">
        {label}
        <ul>
          {days.map((day) => (
            <li key={day.day}>
              {shortDay(day.day)} {day.value.toLocaleString("ko-KR")}
              {unit}
            </li>
          ))}
        </ul>
      </figcaption>
    </figure>
  );
}
