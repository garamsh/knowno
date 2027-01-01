"use client";

import {
  createContext,
  type CSSProperties,
  type ReactNode,
  useContext,
  useLayoutEffect,
  useRef,
  useState,
  useSyncExternalStore,
} from "react";

import { HomeGrass } from "@/design/home-grass";
import { HomeScene } from "@/design/home-scene";

import { StreakDays, type WeekDay } from "./streak-days";

/** Where this browser keeps what 홈 has shown of today's goal, by account. */
export const goalDayKey = "knowno.goal-day";

/** How long 홈 moves: the moment before it, then the movement of ADR 0351. */
const leadMs = 300;
export const goalDayMs = leadMs + 1500;

/** What 홈 has shown an account of a day: how far its goal was last seen done, and whether met. */
type Seen = { date: number; share: number; met: boolean };

function isSeen(value: unknown): value is Seen {
  return (
    typeof value === "object" &&
    value !== null &&
    "date" in value &&
    "share" in value &&
    "met" in value &&
    typeof value.date === "number" &&
    typeof value.share === "number" &&
    typeof value.met === "boolean"
  );
}

/** What is stored, by account; nothing where it cannot be read. */
function stored(): [string, Seen][] {
  try {
    const value: unknown = JSON.parse(window.localStorage.getItem(goalDayKey) ?? "{}");
    if (typeof value !== "object" || value === null) return [];
    return Object.entries(value).filter((entry): entry is [string, Seen] => isSeen(entry[1]));
  } catch {
    return [];
  }
}

const readSeen = (owner: string, date: number): Seen | undefined =>
  stored().find(([key, seen]) => key === owner && seen.date === date)?.[1];

/** Keeps [seen] as [owner]'s, beside what other accounts saw that day; earlier days are dropped. */
function writeSeen(owner: string, seen: Seen) {
  const kept = stored().filter(([key, other]) => key !== owner && other.date === seen.date);
  try {
    window.localStorage.setItem(
      goalDayKey,
      JSON.stringify(Object.fromEntries([...kept, [owner, seen]])),
    );
  } catch {
    // Storage refused: it may move again on the next 홈 open.
  }
}

/**
 * The script a server-drawn 홈 runs as it is parsed, where today is met: while [owner] has not seen
 * it so on [date], its streak is held back until the page can draw it as the movement starts.
 */
const holdScript = (owner: string, date: number) =>
  `try{var s=JSON.parse(localStorage.getItem(${JSON.stringify(goalDayKey)})||"{}")[${JSON.stringify(owner).replaceAll("<", "\\u003c")}];if(!(s&&s.date===${String(date)}&&s.met)&&!matchMedia("(prefers-reduced-motion: reduce)").matches)document.currentScript.parentElement.setAttribute("data-goal-hold","")}catch(e){}`;

const Moving = createContext<{ from: number; grew: boolean } | null>(null);

const never = () => () => {};

/**
 * The first time 홈 is seen with today's goal met, today's circle fills from where 홈 last showed
 * it, its check comes with the new count and the grass grows by the day (ADR 0380); once a study
 * day for [owner], in this browser. It waits while the tab is hidden, and under reduce motion
 * everything is drawn as it ends. [today] is the week's last day, [end] when it ends and [grew]
 * whether it added a day to the grass. What it moves is drawn by [GoalScene], [GoalGrass] and
 * [GoalStreak] in [children].
 */
export function GoalDay({
  owner,
  today,
  end,
  grew,
  children,
}: {
  owner: string | null;
  today: WeekDay | undefined;
  end: number;
  grew: boolean;
  children: ReactNode;
}) {
  const root = useRef<HTMLDivElement>(null);
  const [from, setFrom] = useState<number | null>(null);
  // True on the server and as its page is taken over, where the script is part of the HTML.
  const served = useSyncExternalStore(
    never,
    () => false,
    () => true,
  );
  const date = today?.date;
  const state = today?.state;
  const met = state === "met";
  const share = typeof state === "object" ? state.finished / state.goal : null;

  useLayoutEffect(() => {
    let frame = 0;
    let timer = 0;
    const look = () => {
      if (owner === null || date === undefined || document.visibilityState === "hidden") return;
      document.removeEventListener("visibilitychange", look);
      if (share !== null) writeSeen(owner, { date, share, met: false });
      const seen = readSeen(owner, date);
      if (!met || seen?.met) return;
      const spend = () => {
        writeSeen(owner, { date, share: 1, met: true });
      };
      // A day gone by since it was read is not told of.
      if (
        Date.now() >= end ||
        (typeof window.matchMedia === "function" &&
          window.matchMedia("(prefers-reduced-motion: reduce)").matches)
      ) {
        spend();
        return;
      }
      setFrom(seen?.share ?? 0);
      // Spent once it is drawn, so an effect run again before that still moves.
      frame = requestAnimationFrame(spend);
      timer = window.setTimeout(() => {
        setFrom(null);
      }, goalDayMs);
    };
    document.addEventListener("visibilitychange", look);
    look();
    root.current?.removeAttribute("data-goal-hold");
    return () => {
      document.removeEventListener("visibilitychange", look);
      cancelAnimationFrame(frame);
      window.clearTimeout(timer);
      setFrom(null);
    };
  }, [owner, date, end, met, share]);

  const style: CSSProperties & Record<"--met-lead", string> = {
    "--met-lead": `${String(leadMs)}ms`,
  };
  return (
    <div ref={root} className="contents" style={style} suppressHydrationWarning>
      {served && met && owner !== null && date !== undefined && (
        <script dangerouslySetInnerHTML={{ __html: holdScript(owner, date) }} />
      )}
      <Moving value={from === null ? null : { from, grew }}>{children}</Moving>
    </div>
  );
}

/** 홈's sky scene, its grass growing while today's does. */
export function GoalScene({ grass }: { grass: number }) {
  return <HomeScene grass={grass} growing={useContext(Moving)?.grew} />;
}

/** 홈's ground of grass, today's growing on it. */
export function GoalGrass({ days, className }: { days: number; className: string }) {
  return <HomeGrass days={days} growing={useContext(Moving)?.grew} className={className} />;
}

/** 홈's streak, today's circle moving to met. */
export function GoalStreak({ streak, week }: { streak: number; week: WeekDay[] }) {
  return <StreakDays streak={streak} week={week} metFrom={useContext(Moving)?.from ?? null} />;
}
