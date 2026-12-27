"use client";

import { X } from "lucide-react";
import { type ReactNode, useId } from "react";

import { useModalDialog } from "@/design/sheet";

/**
 * A screen of the making of cards, the whole window at any width: "닫기" and what [bar] holds over
 * the [title] and the [lines] under it, which stay over the scrolling [children], and the [actions]
 * fixed at the foot. In a window short for its text all but the foot scroll together, and in one of
 * a few lines that too. Where [notes] is given, the title and they are read out as they change. From 1024 px the column is centred, or, with [beside], stands right of it.
 */
export function MakingScreen({
  title,
  notes,
  lines,
  bar,
  beside,
  children,
  actions,
  close,
  held = false,
}: {
  title: string;
  /** What is said under the title of the same thing. */
  notes?: string[];
  lines?: ReactNode;
  bar?: ReactNode;
  beside?: ReactNode;
  children: ReactNode;
  actions?: ReactNode;
  close: () => void;
  /** Whether "닫기" can do nothing now. */
  held?: boolean;
}) {
  const dialog = useModalDialog(close);
  const heading = useId();
  return (
    <dialog
      {...dialog}
      aria-labelledby={heading}
      className="fixed inset-x-0 top-[var(--visible-top,0px)] m-0 h-[var(--visible-height,100dvh)] w-full max-h-none max-w-none overflow-hidden bg-ground break-keep p-0 text-ink"
    >
      <div className="flex h-full min-h-0 flex-col pt-[env(safe-area-inset-top)] pb-[env(safe-area-inset-bottom)]">
        <header className="flex min-h-flat-button shrink-0 items-center justify-between gap-2 py-1 pr-gutter pl-2.5 lg:px-4">
          <button
            type="button"
            aria-label="닫기"
            disabled={held}
            onClick={close}
            className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-chip disabled:opacity-40"
          >
            <X aria-hidden className="size-6" />
          </button>
          <div className="flex items-center gap-1">{bar}</div>
        </header>
        <div
          className={`mx-auto grid min-h-0 w-full flex-1 lg:px-gutter lg:pb-8 ${beside ? "max-w-made lg:grid-cols-2 lg:gap-9" : "max-w-making"}`}
        >
          {beside && <div className="hidden min-h-0 flex-col lg:flex">{beside}</div>}
          <div className="flex min-h-0 min-w-0 flex-col short:scroll-pb-28 short:overflow-y-auto short:overscroll-contain">
            <div className="shrink-0 px-gutter pt-1 lg:px-0">
              <div aria-live={notes && "polite"} aria-atomic={notes && true}>
                <h2 id={heading} className="text-title break-keep">
                  {title}
                </h2>
                {notes?.map((note) => (
                  <p key={note} className="text-note text-ink-2">
                    {note}
                  </p>
                ))}
              </div>
              {lines}
            </div>
            <div className="flex min-h-0 flex-1 flex-col overflow-y-auto overscroll-contain mask-[linear-gradient(#000_calc(100%-28px),transparent)] px-gutter pb-7 lg:px-0 short:shrink-0 short:basis-auto short:overflow-visible short:mask-none">
              {children}
            </div>
            {actions && (
              <div className="shrink-0 pt-3 pb-5 lg:pb-0 short:sticky short:bottom-0 short:bg-ground tiny:static">
                {actions}
              </div>
            )}
          </div>
        </div>
      </div>
    </dialog>
  );
}
