"use client";

import { ChevronLeft, ChevronRight, X } from "lucide-react";
import { type ReactNode, useId } from "react";

import { useModalDialog } from "@/design/sheet";

const stepClass =
  "pressable flex size-tap-target items-center justify-center rounded-chip disabled:opacity-40";

/**
 * "원본 사진": the photo at [at] of [urls], from the browser's own copy, whole on a screen of its
 * own, with the way to the others where there are several and [foot] under it.
 */
export function PhotoViewer({
  urls,
  at,
  page,
  turn,
  foot,
  close,
}: {
  urls: string[];
  /** The page of a PDF shown, where it is one. */
  page?: number;
  at: number;
  turn: (at: number) => void;
  foot?: ReactNode;
  close: () => void;
}) {
  const dialog = useModalDialog(close);
  const heading = useId();
  const noun = page === undefined ? "사진" : "쪽";
  const title =
    page !== undefined
      ? `원본 PDF ${String(page)}쪽`
      : urls.length > 1
        ? `원본 사진 ${String(at + 1)}/${String(urls.length)}`
        : "원본 사진";
  return (
    <dialog
      {...dialog}
      aria-labelledby={heading}
      className="fixed inset-0 m-0 size-full max-h-none max-w-none bg-ground p-0 text-ink"
    >
      <div className="flex h-dvh flex-col px-gutter pt-[env(safe-area-inset-top)] pb-[max(var(--spacing-gutter),env(safe-area-inset-bottom))]">
        <header className="-mx-2.5 grid min-h-flat-button shrink-0 grid-cols-[1fr_auto_1fr] items-center">
          <button
            type="button"
            aria-label="닫기"
            onClick={close}
            className="pressable flex size-tap-target items-center justify-center rounded-chip"
          >
            <X aria-hidden className="size-6" />
          </button>
          <h2 id={heading} aria-live="polite" className="text-note font-semibold">
            {title}
          </h2>
          {urls.length > 1 && (
            <div className="flex justify-end">
              <button
                type="button"
                aria-label={`앞 ${noun}`}
                disabled={at === 0}
                onClick={() => {
                  turn(at - 1);
                }}
                className={stepClass}
              >
                <ChevronLeft aria-hidden />
              </button>
              <button
                type="button"
                aria-label={`다음 ${noun}`}
                disabled={at === urls.length - 1}
                onClick={() => {
                  turn(at + 1);
                }}
                className={stepClass}
              >
                <ChevronRight aria-hidden />
              </button>
            </div>
          )}
        </header>
        <div className="flex min-h-0 flex-1 items-center justify-center overflow-auto [touch-action:pinch-zoom_pan-x_pan-y]">
          {/* eslint-disable-next-line @next/next/no-img-element -- the browser's own copy of the photo, a blob no loader serves */}
          <img src={urls[at]} alt={title} className="max-h-full max-w-full rounded-button" />
        </div>
        {foot}
      </div>
    </dialog>
  );
}
