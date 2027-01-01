"use client";

import {
  type KeyboardEvent,
  type ReactNode,
  type SyntheticEvent,
  useEffect,
  useId,
  useLayoutEffect,
  useRef,
} from "react";

import { AppIcon } from "@/design/app-icon";
import { keepFocusInside } from "./focus-trap";
import { useBackEntry } from "./use-back-entry";

/**
 * A native modal dialog open while mounted: focus moves in and returns to what opened it, Tab
 * stays inside, and Escape and the browser's back call [close], as the phone's back pops its top
 * route. It follows the part of the page the browser shows, `--visible-top` and
 * `--visible-height`, so an on-screen keyboard, which shrinks that part, does not cover its foot,
 * as the phone's screen and sheet sit above the keyboard. While [busy], neither closes it.
 */
export function useModalDialog(close: () => void, busy = false) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const dialog = ref.current;
    const trigger = document.activeElement;
    dialog?.showModal();
    return () => {
      dialog?.close();
      if (trigger instanceof HTMLElement) trigger.focus();
    };
  }, []);
  useLayoutEffect(() => {
    const dialog = ref.current;
    const view = window.visualViewport;
    if (!dialog || !view) return;
    const follow = () => {
      dialog.style.setProperty("--visible-top", `${String(view.offsetTop)}px`);
      dialog.style.setProperty("--visible-height", `${String(view.height)}px`);
    };
    follow();
    view.addEventListener("resize", follow);
    view.addEventListener("scroll", follow);
    return () => {
      view.removeEventListener("resize", follow);
      view.removeEventListener("scroll", follow);
    };
  }, []);
  const leave = () => {
    if (!busy) close();
  };
  useBackEntry(leave);
  return {
    ref,
    "aria-modal": true,
    onCancel: (event: SyntheticEvent) => {
      event.preventDefault();
      event.stopPropagation();
      leave();
    },
    // A browser closes a dialog whose cancel was prevented once already, whatever its state here.
    onClose: () => {
      if (busy) ref.current?.showModal();
    },
    onKeyDown: (event: KeyboardEvent<HTMLDialogElement>) => {
      event.stopPropagation();
      keepFocusInside(event);
    },
  } as const;
}

/**
 * The one modal sheet, as the phone's `AppSheet`: at the foot below 1024 px and centred from it,
 * its [title] beside "닫기", over its scrolling [description], which the dialog is described by,
 * and [children]; a click on the scrim closes it. While [busy], nothing closes it but the caller.
 */
export function Sheet({
  title,
  description,
  children,
  busy = false,
  compact = false,
  covered = false,
  quiet = false,
  larger = false,
  close,
}: {
  title: string;
  description?: string;
  children: ReactNode;
  busy?: boolean;
  /** Whether a short screen draws it closer, so what stands at its foot needs no scroll. */
  compact?: boolean;
  /** Whether a question stands in its place: out of sight, its state kept. */
  covered?: boolean;
  /** Whether it opened by itself: the dialog takes the focus, so no control is ringed. */
  quiet?: boolean;
  /** Whether [description] is in the body's size. */
  larger?: boolean;
  close: () => void;
}) {
  const dialog = useModalDialog(close, busy);
  const { ref } = dialog;
  // After the effect above has opened it, which focuses its first control.
  useEffect(() => {
    if (quiet) ref.current?.focus();
  }, [quiet, ref]);
  const heading = useId();
  const described = useId();
  return (
    <dialog
      {...dialog}
      tabIndex={quiet ? -1 : undefined}
      aria-labelledby={heading}
      aria-describedby={description === undefined ? undefined : described}
      onClick={(event) => {
        if (event.target === event.currentTarget && !busy) close();
      }}
      className={`fixed inset-x-0 top-[calc(var(--visible-top,0px)+var(--visible-height,100dvh))] bottom-auto m-0 max-h-[var(--visible-height,100dvh)] w-full max-w-none -translate-y-full overflow-hidden rounded-t-sheet bg-ground break-keep p-0 text-ink backdrop:bg-scrim lg:inset-0 lg:m-auto lg:max-h-[90dvh] lg:max-w-list lg:translate-y-0 lg:rounded-sheet ${covered ? "invisible" : ""} ${quiet ? "outline-none" : ""}`}
    >
      <div
        className={`flex min-h-0 flex-col pb-[env(safe-area-inset-bottom)] ${compact ? "max-h-[calc(var(--visible-height,100dvh)*0.92)]" : "max-h-[calc(var(--visible-height,100dvh)*0.9)]"}`}
      >
        <header
          className={`flex shrink-0 items-center justify-between gap-3 px-gutter py-3 ${compact ? "low:py-1.5" : ""}`}
        >
          <h2 id={heading} className="text-title break-keep">
            {title}
          </h2>
          <button
            type="button"
            aria-label="닫기"
            disabled={busy}
            onClick={close}
            className="pressable flex size-tap-target shrink-0 items-center justify-center rounded-button"
          >
            <AppIcon name="close" className="size-5" />
          </button>
        </header>
        <div
          className={`min-h-0 overflow-y-auto overscroll-contain px-gutter pb-4 ${compact ? "low:pb-2" : ""}`}
        >
          {description !== undefined && (
            <p
              id={described}
              className={`break-keep text-muted ${larger ? "text-body" : "text-secondary"}`}
            >
              {description}
            </p>
          )}
          {children}
        </div>
      </div>
    </dialog>
  );
}
