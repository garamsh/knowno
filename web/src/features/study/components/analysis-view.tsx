"use client";

import Link from "next/link";
import { type ReactNode, useId, useState } from "react";

import { AppIcon } from "@/design/app-icon";
import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import type { AppGlyph } from "@/design/icon-drawings";
import { Sheet } from "@/design/sheet";

import type { Analysis, DayStudy, StuckNote, UpcomingDay } from "../analysis";
import type { AnalysisNote, AnalysisRead, WrongRow } from "../read-analysis";
import { heatLevel } from "../stats";

/** What the 분석 page shows: what the server read, and where its 공부하기 links go. */
export type AnalysisViewProps = AnalysisRead & {
  /** The most often missed note's session, or its page where it has nothing left today. */
  stuckHref: string | null;
  /** A session over every note. */
  studyHref: string;
  /** Each often missed note's cover, by its id. */
  covers: Map<string, ReactNode>;
};

/** How many of the cards often missed the page itself shows. */
const missedShown = 3;

/** The weeks of study days a narrow page and a wide one show. */
const narrowWeeks = 14;
const wideWeeks = 26;

const day = 86_400_000;

/** The heatmap's shade of a day, from one without a card to the busiest third (ADR 0151). */
const heatShades = ["bg-heat-0", "bg-heat-1", "bg-heat-2", "bg-heat-3"] as const;

function shadeOf(entry: DayStudy | undefined, most: number): string {
  return heatShades[heatLevel(entry?.cards ?? 0, most)] ?? heatShades[0];
}

/** The calendar date at midnight UTC [date] names, written in Korean as [options] ask. */
function format(date: number, options: Intl.DateTimeFormatOptions): string {
  return new Intl.DateTimeFormat("ko-KR", { ...options, timeZone: "UTC" }).format(date);
}

const dateLabel = (date: number) => format(date, { month: "long", day: "numeric" });
const weekdayName = (date: number) => format(date, { weekday: "long" });
const weekdayLetter = (date: number) => format(date, { weekday: "short" });

/** [minutes] as "45분", with the hours once there is one. */
function minutesLabel(minutes: number): string {
  return minutes < 60
    ? `${String(minutes)}분`
    : `${String(Math.floor(minutes / 60))}시간 ${String(minutes % 60)}분`;
}

const wholeMinutes = (milliseconds: number) => Math.floor(milliseconds / 60_000);

/** The Monday of the week [date] is in. */
function mondayOf(date: number): number {
  return date - ((new Date(date).getUTCDay() + 6) % 7) * day;
}

/**
 * The 분석 page's content (ADR 0319): a suggestion, or that it is still learning; the notes often
 * missed, the cards often missed, what is remembered now, the cards ahead and the study days. From
 * 1024 px they stand in two columns, each panel at its own height. Every chart states its values
 * in words.
 */
export function AnalysisView(props: AnalysisViewProps) {
  const { analysis, notes } = props;
  if (analysis.firstAnswer === null) return <Empty {...props} />;
  const stuck = analysis.stuck.flatMap((note) => {
    const found = notes.get(note.deckId);
    return found ? [{ note, found }] : [];
  });
  return (
    <div className="flex flex-col gap-3.5">
      {analysis.judged ? <SuggestionPanel {...props} /> : <Learning />}
      <div className="flex flex-col gap-3.5 lg:flex-row lg:items-start">
        <div className="flex min-w-0 flex-1 flex-col gap-3.5">
          {stuck.length > 0 && <Stuck notes={stuck} covers={props.covers} href={props.stuckHref} />}
          {props.wrong.length > 0 && <Wrong missed={props.wrong} />}
          <Remembered analysis={analysis} studyHref={props.studyHref} />
        </div>
        <div className="flex min-w-0 flex-1 flex-col gap-3.5">
          <Upcoming days={analysis.upcoming} />
          <Studied {...props} />
        </div>
      </div>
    </div>
  );
}

/** A panel on the surface, under its title and icon with an optional action at its end. */
function Panel({
  glyph,
  title,
  action,
  children,
}: {
  glyph: AppGlyph;
  title: string;
  action?: ReactNode;
  children: ReactNode;
}) {
  const heading = useId();
  return (
    <section aria-labelledby={heading} className="flex flex-col gap-3 rounded-panel bg-surface p-5">
      <div className="flex flex-wrap items-center justify-between gap-x-2">
        <h2 id={heading} className="flex items-center gap-2 text-body-strong text-ink">
          <AppIcon name={glyph} />
          {title}
        </h2>
        {/* The action's touch target reaches past its heading, so every title stands as high. */}
        {action ? <div className="-my-3">{action}</div> : null}
      </div>
      {children}
    </section>
  );
}

/** A panel's action: a link to [href], or a button. */
const actionClass =
  "pressable flex min-h-tap-target items-center gap-0.5 rounded-button text-label text-accent outline-offset-2 focus-visible:outline-2";

function ActionLink({ href, children }: { href: string; children: string }) {
  return (
    <Link href={href} className={actionClass}>
      {children}
      <AppIcon name="chevron-right" className="size-4" />
    </Link>
  );
}

function ActionButton({ onClick, children }: { onClick: () => void; children: string }) {
  return (
    <button type="button" onClick={onClick} className={`${actionClass} cursor-pointer`}>
      {children}
      <AppIcon name="chevron-right" className="size-4" />
    </button>
  );
}

/** For someone who has answered nothing: that, and a link to start where there is a card. */
function Empty({ hasCards, studyHref }: AnalysisViewProps) {
  return (
    <div className="flex flex-col items-center gap-4 rounded-panel bg-surface p-5 text-center">
      <Mascot expression="thinking" className="size-23" />
      <p className="text-body-strong break-keep text-ink">아직 공부한 기록이 없어요</p>
      {hasCards && (
        <Link href={studyHref} className={`${buttonClass("primary")} self-stretch`}>
          공부하기
        </Link>
      )}
    </div>
  );
}

function SuggestionPanel({ analysis, notes }: AnalysisViewProps) {
  const { suggestion } = analysis;
  if (!suggestion) return null;
  const note = suggestion.stuck === null ? undefined : notes.get(suggestion.stuck);
  const stuck = note ? `${note.deck.name}에서 가장 자주 틀렸어요` : null;
  const busy =
    suggestion.busy === null ? null : `${weekdayName(suggestion.busy)}에 볼 카드가 가장 많아요`;
  const title = stuck ?? busy;
  if (title === null) return null;
  return (
    <div className="relative flex min-h-24 flex-col justify-center gap-1 overflow-hidden rounded-panel bg-brand-tint p-5 pr-32">
      <p className="text-body-strong break-keep text-ink">{title}</p>
      {stuck !== null && busy !== null && (
        <p className="text-secondary break-keep text-ink-2">{busy}</p>
      )}
      <Mascot expression="thinking" className="absolute right-4 -bottom-2 size-23" />
    </div>
  );
}

/** In place of the suggestion and the stuck notes until a note has answers enough to be judged. */
function Learning() {
  return (
    <div className="flex items-center gap-4 rounded-panel bg-surface p-5">
      <Mascot expression="thinking" className="size-23 shrink-0" />
      <div className="flex flex-col gap-2">
        <p className="text-body-strong break-keep text-ink">아직 알아 가는 중이에요</p>
        <p className="text-secondary break-keep text-ink-2">
          더 공부하면 자주 막히는 노트를 보여 드려요
        </p>
      </div>
    </div>
  );
}

/** The share known, rounded down, so a note under 90% never reads as 90%. */
const knownPercent = (note: StuckNote) => Math.floor((note.known * 100) / note.reviews);

function Stuck({
  notes,
  covers,
  href,
}: {
  notes: { note: StuckNote; found: AnalysisNote }[];
  covers: Map<string, ReactNode>;
  href: string | null;
}) {
  return (
    <Panel
      glyph="notes"
      title="자주 막히는 노트"
      action={href !== null && <ActionLink href={href}>공부하기</ActionLink>}
    >
      <ul className="flex flex-col gap-4">
        {notes.map(({ note, found: { deck } }, index) => (
          <li key={deck.id} className="flex items-center gap-3">
            {covers.get(deck.id)}
            <div className="flex min-w-0 flex-1 flex-col gap-2">
              <div className="flex flex-wrap items-center justify-between gap-x-2">
                <p className="text-label break-words text-ink">{deck.name}</p>
                <p className="text-body-strong text-ink">
                  {/* The measure is named on the first alone. */}
                  <span className={index === 0 ? "text-caption text-ink-2" : "sr-only"}>
                    맞힌 비율{" "}
                  </span>
                  {knownPercent(note)}%
                </p>
              </div>
              <span aria-hidden className="h-2.5 overflow-hidden rounded-full bg-hairline">
                <span
                  className={`block h-full rounded-full ${index === 0 ? "bg-accent" : "bg-progress-learning"}`}
                  style={{ width: `${String((note.known / note.reviews) * 100)}%` }}
                />
              </span>
            </div>
          </li>
        ))}
      </ul>
    </Panel>
  );
}

/** A card often missed: its front, what it answers and on how many days it was missed. */
function MissedList({ missed }: { missed: WrongRow[] }) {
  return (
    <ul className="divide-y divide-hairline">
      {missed.map(({ id, front, back, days }) => (
        <li key={id} className="flex min-h-12 items-center gap-3 py-2">
          <p className="w-30 shrink-0 self-center text-body break-words text-ink">{front}</p>
          <p className="flex min-w-0 flex-1 items-center self-stretch border-l border-outline pl-4 text-body break-words text-ink">
            {back}
          </p>
          <p className="text-caption text-dont-know-text">
            <span className="text-body-strong">{days}</span>번 틀림
          </p>
        </li>
      ))}
    </ul>
  );
}

function Wrong({ missed }: { missed: WrongRow[] }) {
  const [all, setAll] = useState(false);
  return (
    <Panel
      glyph="card-wrong"
      title="자주 틀리는 카드"
      action={
        missed.length > missedShown && (
          <ActionButton
            onClick={() => {
              setAll(true);
            }}
          >
            {`${String(missed.length)}장 모두 보기`}
          </ActionButton>
        )
      }
    >
      <MissedList missed={missed.slice(0, missedShown)} />
      {all && (
        <Sheet
          title="자주 틀리는 카드"
          close={() => {
            setAll(false);
          }}
        >
          <MissedList missed={missed} />
        </Sheet>
      )}
    </Panel>
  );
}

function Remembered({ analysis, studyHref }: { analysis: Analysis; studyHref: string }) {
  // A part without a card is left out, of the bar and of the legend.
  const parts = [
    { label: "익힘", count: analysis.mastered, tone: "bg-accent" },
    { label: "외우는 중", count: analysis.learning, tone: "bg-progress-learning" },
    { label: "새 카드", count: analysis.fresh, tone: "bg-progress-new" },
  ].filter((part) => part.count > 0);
  return (
    <Panel glyph="card-known" title="지금 기억하는 카드">
      <p className="flex flex-wrap items-baseline gap-x-3">
        <span className="text-figure text-ink">{analysis.remembered}장</span>
        <span className="text-secondary text-ink-2">배운 카드 {analysis.reviewed}장 중</span>
      </p>
      <span aria-hidden className="flex h-3.5 gap-0.5 overflow-hidden rounded-full">
        {parts.map((part) => (
          <span
            key={part.label}
            className={`min-w-1 basis-0 rounded-xs ${part.tone}`}
            style={{ flexGrow: part.count }}
          />
        ))}
      </span>
      <dl className="flex flex-wrap gap-x-7 gap-y-3">
        {parts.map((part) => (
          <div key={part.label}>
            <dt className="flex items-center gap-2 text-caption text-ink-2">
              <span aria-hidden className={`size-3 rounded-xs ${part.tone}`} />
              {part.label}
            </dt>
            <dd className="text-body-strong text-ink">{part.count}장</dd>
          </div>
        ))}
      </dl>
      {analysis.fading > 0 && (
        <div className="mt-1 flex flex-wrap items-center justify-between gap-x-2 border-t border-hairline pt-3">
          <p className="flex flex-wrap items-baseline gap-x-2">
            <span className="text-label text-ink">곧 잊을 카드</span>
            <span className="text-body-strong text-ink">{analysis.fading}장</span>
          </p>
          <ActionLink href={studyHref}>공부하기</ActionLink>
        </div>
      )}
    </Panel>
  );
}

function Upcoming({ days }: { days: UpcomingDay[] }) {
  const most = Math.max(...days.map((entry) => entry.cards));
  return (
    <Panel glyph="calendar" title="앞으로 볼 카드">
      {most === 0 ? (
        <p className="text-secondary break-keep text-ink-2">앞으로 7일 동안 볼 카드가 없어요</p>
      ) : (
        <ul className="flex items-end gap-2">
          {days.map((entry, index) => {
            const label = index === 0 ? "내일" : weekdayLetter(entry.date);
            return (
              <li
                key={entry.date}
                aria-label={`${label} ${String(entry.cards)}장`}
                className="flex min-w-0 flex-1 flex-col items-center gap-1 text-caption"
              >
                <span
                  aria-hidden
                  className={entry.cards === most ? "font-extrabold text-ink" : "text-ink-2"}
                >
                  {entry.cards}
                </span>
                <span
                  aria-hidden
                  className={`w-full rounded-t-lg rounded-b-sm ${index === 0 ? "bg-accent" : "bg-progress-learning"}`}
                  style={{ height: `${String((entry.cards / most) * 5)}rem` }}
                />
                <span aria-hidden className={index === 0 ? "text-accent" : "text-ink-2"}>
                  {label}
                </span>
              </li>
            );
          })}
        </ul>
      )}
    </Panel>
  );
}

function Studied({ analysis, today, streak, bestStreak }: AnalysisViewProps) {
  const [calendar, setCalendar] = useState(false);
  const last = analysis.lastWeekTimeMs;
  const difference = last === null ? null : wholeMinutes(analysis.weekTimeMs) - wholeMinutes(last);
  return (
    <Panel
      glyph="sprout"
      title="공부한 날"
      action={
        !analysis.firstWeek && (
          <ActionButton
            onClick={() => {
              setCalendar(true);
            }}
          >
            달력 보기
          </ActionButton>
        )
      }
    >
      {analysis.firstWeek ? (
        <Week studied={analysis.studied} today={today} />
      ) : (
        <>
          <Weeks
            studied={analysis.studied}
            today={today}
            weeks={narrowWeeks}
            className="lg:hidden"
          />
          <Weeks
            studied={analysis.studied}
            today={today}
            weeks={wideWeeks}
            className="hidden lg:flex"
          />
        </>
      )}
      <dl className="mt-1 grid grid-cols-2 divide-x divide-hairline border-t border-hairline pt-3">
        <Figure
          title="이어서 공부"
          figure={`${String(streak)}일`}
          line={analysis.firstWeek ? null : `가장 길게 ${String(bestStreak)}일`}
        />
        <Figure
          title="이번 주 공부"
          figure={minutesLabel(wholeMinutes(analysis.weekTimeMs))}
          line={
            difference === null
              ? null
              : difference === 0
                ? "지난주와 같아요"
                : `지난주보다 ${minutesLabel(Math.abs(difference))} ${difference > 0 ? "더" : "덜"}`
          }
        />
      </dl>
      {calendar && (
        <Sheet
          title="공부한 날"
          close={() => {
            setCalendar(false);
          }}
        >
          <Calendar studied={analysis.studied} today={today} />
        </Sheet>
      )}
    </Panel>
  );
}

function Figure({ title, figure, line }: { title: string; figure: string; line: string | null }) {
  return (
    <div className="pr-3 not-first:pl-4">
      <dt className="text-caption break-keep text-ink-2">{title}</dt>
      <dd className="text-body-strong text-ink">{figure}</dd>
      {line !== null && <dd className="text-caption break-keep text-ink-2">{line}</dd>}
    </div>
  );
}

/** This week's seven days, each under its letter, for the first week. */
function Week({ studied, today }: { studied: Map<number, DayStudy>; today: number }) {
  const dates = Array.from({ length: 7 }, (_, index) => mondayOf(today) + index * day);
  const most = Math.max(...dates.map((date) => studied.get(date)?.cards ?? 0));
  return (
    <ul className="grid grid-cols-7 gap-2">
      {dates.map((date) => {
        const entry = studied.get(date);
        return (
          <li
            key={date}
            aria-label={`${weekdayName(date)} ${String(entry?.cards ?? 0)}장`}
            className={`flex aspect-square items-center justify-center rounded-cover text-secondary ${shadeOf(entry, most)} ${
              heatLevel(entry?.cards ?? 0, most) > 1 ? "text-surface" : "text-ink"
            } ${date === today ? "outline-2 outline-today-mark" : ""}`}
          >
            <span aria-hidden>{weekdayLetter(date)}</span>
          </li>
        );
      })}
    </ul>
  );
}

/** [weeks] weeks of study days, this one last, a column each from Monday, and their shades. */
function Weeks({
  studied,
  today,
  weeks,
  className,
}: {
  studied: Map<number, DayStudy>;
  today: number;
  weeks: number;
  className: string;
}) {
  const first = mondayOf(today) - (weeks - 1) * 7 * day;
  const dates = Array.from({ length: weeks * 7 }, (_, index) => first + index * day);
  const entries = dates.flatMap((date) => studied.get(date) ?? []);
  const most = Math.max(0, ...entries.map((entry) => entry.cards));
  return (
    <div className={`flex flex-col gap-2 ${className}`}>
      <div
        role="img"
        aria-label={`최근 ${String(weeks)}주 동안 ${String(entries.length)}일 공부했어요`}
        className="grid grid-flow-col grid-rows-7 gap-1"
      >
        {dates.map((date) => (
          <span
            key={date}
            className={`aspect-square rounded-sm ${shadeOf(studied.get(date), most)} ${
              date === today ? "outline-2 outline-today-mark" : ""
            }`}
          />
        ))}
      </div>
      <p aria-hidden className="flex items-center justify-end gap-1 text-caption text-ink-2">
        적게
        {heatShades.map((shade) => (
          <span key={shade} className={`size-3 rounded-xs ${shade}`} />
        ))}
        많이
      </p>
    </div>
  );
}

/** The first of the month [by] months from the one [date] is in. */
function monthStart(date: number, by = 0): number {
  const of = new Date(date);
  return Date.UTC(of.getUTCFullYear(), of.getUTCMonth() + by, 1);
}

/** The study days month by month, from Monday, with what the chosen day holds. */
function Calendar({ studied, today }: { studied: Map<number, DayStudy>; today: number }) {
  const [month, setMonth] = useState(() => monthStart(today));
  const [chosen, setChosen] = useState(today);
  const next = monthStart(month, 1);
  const dates = Array.from({ length: (next - month) / day }, (_, index) => month + index * day);
  const most = Math.max(0, ...dates.map((date) => studied.get(date)?.cards ?? 0));
  const first = Math.min(today, ...studied.keys());
  const blanks = (new Date(month).getUTCDay() + 6) % 7;
  const entry = studied.get(chosen);
  /** Shows the month [by] months on, its last studied day chosen, or its first. */
  const turn = (by: number) => {
    const to = monthStart(month, by);
    const within = [...studied.keys()].filter((date) => monthStart(date) === to);
    setMonth(to);
    setChosen(within.length > 0 ? Math.max(...within) : to);
  };
  const turnClass =
    "pressable flex size-tap-target cursor-pointer items-center justify-center rounded-button outline-offset-2 focus-visible:outline-2 disabled:cursor-default disabled:opacity-50";
  return (
    <div className="flex flex-col gap-3">
      <div className="flex items-center justify-between">
        <button
          type="button"
          aria-label="이전 달"
          disabled={month <= monthStart(first)}
          onClick={() => {
            turn(-1);
          }}
          className={turnClass}
        >
          <AppIcon name="left" />
        </button>
        <p className="text-body-strong text-ink">
          {format(month, { year: "numeric", month: "long" })}
        </p>
        <button
          type="button"
          aria-label="다음 달"
          disabled={month >= monthStart(today)}
          onClick={() => {
            turn(1);
          }}
          className={turnClass}
        >
          <AppIcon name="right" />
        </button>
      </div>
      <div className="grid grid-cols-7 gap-1">
        {Array.from({ length: 7 }, (_, index) => (
          // 5 January 2026 is a Monday.
          <span key={index} aria-hidden className="text-center text-caption text-ink-2">
            {weekdayLetter(Date.UTC(2026, 0, 5) + index * day)}
          </span>
        ))}
        {Array.from({ length: blanks }, (_, index) => (
          <span key={`blank ${String(index)}`} />
        ))}
        {dates.map((date) => {
          const cards = studied.get(date)?.cards ?? 0;
          return (
            <button
              key={date}
              type="button"
              aria-label={`${dateLabel(date)} ${String(cards)}장`}
              aria-pressed={date === chosen}
              disabled={date > today}
              onClick={() => {
                setChosen(date);
              }}
              className={`aspect-square cursor-pointer rounded-md text-secondary outline-offset-2 focus-visible:outline-2 disabled:cursor-default ${
                date === chosen
                  ? "bg-accent text-surface"
                  : `${shadeOf(studied.get(date), most)} ${
                      heatLevel(cards, most) > 1
                        ? "text-surface"
                        : date > today
                          ? "text-ink-2"
                          : "text-ink"
                    }`
              } ${date === today ? "outline-2 outline-today-mark" : ""}`}
            >
              {new Date(date).getUTCDate()}
            </button>
          );
        })}
      </div>
      <div aria-live="polite" className="text-center">
        <p className="text-body-strong text-ink">{dateLabel(chosen)}</p>
        <p className="text-secondary text-ink-2">
          카드 {entry?.cards ?? 0}장 · {minutesLabel(wholeMinutes(entry?.timeMs ?? 0))}
        </p>
      </div>
    </div>
  );
}
