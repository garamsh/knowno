"use client";

import { type ReactNode, useId } from "react";
import { AppIcon } from "@/design/app-icon";
import { useModalDialog } from "@/design/sheet";

/** A pair of buttons on one line at a phone's width: the first sized to its label. */
export const pairClass = "grid grid-cols-[auto_minmax(0,1fr)] gap-3";

/**
 * An authoring flow's screen, as the phone pushes one (ADR 0158): below 1024 px the whole page,
 * its title bar led by "닫기", over the scrolling [children] and the
 * [actions] fixed at its foot; from 1024 px the same in a dialog. The [title] is in the bar, or
 * heads the scrolling content where the phone's screen draws it there ([heading] "body").
 */
export function AuthoringScreen({
  title,
  children,
  actions,
  heading = "bar",
  close,
}: {
  title: string;
  children: ReactNode;
  actions?: ReactNode;
  heading?: "bar" | "body";
  close: () => void;
}) {
  const dialog = useModalDialog(close);
  const titleId = useId();
  return (
    <dialog
      {...dialog}
      aria-labelledby={titleId}
      className="fixed inset-x-0 top-[var(--visible-top,0px)] m-0 h-[var(--visible-height,100dvh)] w-full max-h-none max-w-none overflow-hidden bg-ground break-keep p-0 text-ink backdrop:bg-scrim lg:inset-0 lg:m-auto lg:h-fit lg:max-h-[90dvh] lg:max-w-list lg:rounded-sheet"
    >
      <div className="flex h-full min-h-0 flex-col pt-[env(safe-area-inset-top)] pb-[env(safe-area-inset-bottom)] lg:h-auto lg:max-h-[90dvh]">
        <header className="flex shrink-0 items-center gap-2 px-2 py-2 lg:px-3">
          <button
            type="button"
            aria-label="닫기"
            onClick={close}
            className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-button"
          >
            <AppIcon name="close" className="size-6" />
          </button>
          {heading === "bar" && (
            <h2 id={titleId} className="min-w-0 text-title break-keep">
              {title}
            </h2>
          )}
        </header>
        <div className="min-h-0 flex-1 overflow-y-auto overscroll-contain px-gutter pt-2 pb-4">
          {heading === "body" && (
            <h2 id={titleId} className="text-title break-keep">
              {title}
            </h2>
          )}
          {children}
        </div>
        {actions && <div className="shrink-0 px-gutter pt-2 pb-4">{actions}</div>}
      </div>
    </dialog>
  );
}
