"use client";

import { type ReactNode, useEffect, useState } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { Notice } from "@/design/notice";

import { words } from "./words";

/** A step's one button, flat and as wide as its step. */
export const actClass = `${buttonClass("primary", "panel")} w-full !rounded-settings-group [--edge-colour:transparent] [--edge:0px]`;

/** A sentence with what stands between `**` in bold. */
export function Marked({ words: marked }: { words: string }) {
  return marked.split("**").map((part, index) =>
    index % 2 ? (
      <b key={index} className="font-semibold">
        {part}
      </b>
    ) : (
      part
    ),
  );
}

/** An address as it is typed, on the ground's colour. */
export function Address({ shown }: { shown: string }) {
  return (
    <p className="rounded-settings-group bg-ground px-3 py-2.5 text-settings-note break-all select-all">
      {shown}
    </p>
  );
}

/** That a check found no connection, and under it what [more] there is to try. */
export function NotYet({ more }: { more?: string }) {
  return (
    <div
      role="status"
      className="flex flex-col gap-2 rounded-settings-group bg-ground px-3 py-2.5 text-settings-note break-keep"
    >
      <p>{words.notYet}</p>
      {more && (
        <p>
          <Marked words={more} />
        </p>
      )}
    </div>
  );
}

/** What was just done, said over the page's foot for the four seconds the phone's snack bar stays. */
export function useSaid(): [ReactNode, (words: string) => void] {
  const [said, setSaid] = useState<{ words: string } | null>(null);
  useEffect(() => {
    if (said === null) return;
    const timer = setTimeout(() => {
      setSaid(null);
    }, 4000);
    return () => {
      clearTimeout(timer);
    };
  }, [said]);
  const notice = said && (
    <div className="pointer-events-none fixed inset-x-gutter bottom-[calc(var(--spacing-tab-bar)+max(1rem,env(safe-area-inset-bottom))+0.5rem)] z-20 flex justify-center lg:bottom-6">
      <Notice said={said.words} />
    </div>
  );
  return [
    notice,
    (words) => {
      setSaid({ words });
    },
  ];
}

/** Copies [text], and says [done] or that it could not. */
export async function copyText(text: string, done: string, say: (words: string) => void) {
  try {
    await navigator.clipboard.writeText(text);
    say(done);
    return true;
  } catch {
    say(words.copyFailed);
    return false;
  }
}

export type StepState = "listed" | "done" | "open" | "ahead";

/** A numbered step, joined by a line to the next; a done one opens again by its title. */
export function Step({
  number,
  state,
  last = false,
  title,
  back,
  children,
}: {
  number: number;
  state: StepState;
  last?: boolean;
  title?: string;
  back?: () => void;
  children?: ReactNode;
}) {
  const filled = state === "done" || state === "open";
  const heading = state === "open" ? "font-semibold" : "text-muted";
  return (
    <li aria-current={state === "open" ? "step" : undefined} className="relative flex gap-3">
      {!last && (
        <span
          aria-hidden
          className={`absolute top-7 bottom-0 left-3.25 w-0.5 ${state === "done" ? "bg-primary" : "bg-hairline"}`}
        />
      )}
      <span
        aria-hidden
        className={`relative flex size-7 shrink-0 items-center justify-center rounded-full text-secondary font-semibold ${filled ? "bg-primary text-on-primary" : state === "ahead" ? "bg-ground text-muted" : "bg-ground"}`}
      >
        {state === "done" ? <AppIcon name="check" className="size-4" /> : number}
      </span>
      <div className={`flex min-w-0 flex-1 flex-col gap-2 ${last ? "" : "pb-6"}`}>
        {title !== undefined && (
          <h2 className={`flex min-h-7 items-center text-settings-row ${heading}`}>
            {back ? (
              <button type="button" onClick={back} className="pressable cursor-pointer text-left">
                {title}
              </button>
            ) : (
              title
            )}
          </h2>
        )}
        {state !== "done" && state !== "ahead" && children}
      </div>
    </li>
  );
}
