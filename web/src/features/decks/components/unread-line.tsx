"use client";

import { useLayoutEffect, useRef } from "react";

import { AppIcon } from "@/design/app-icon";

import { unreadOn } from "../photo-name";

/**
 * The one line that says which of several photos have writing not read, as the phone's; a press
 * goes to the first's panel. It names as many as it has room for and counts the rest.
 */
export function UnreadLine({
  numbers,
  ofPdf,
  press,
}: {
  /** The photos' places from 1, or their pages in the PDF. */
  numbers: number[];
  ofPdf: boolean;
  press: () => void;
}) {
  const line = useRef<HTMLSpanElement>(null);
  const whole = unreadOn(numbers, numbers.length, ofPdf);

  // The text is set on the line directly, so what it is measured with renders nothing.
  useLayoutEffect(() => {
    const text = line.current;
    if (!text) return;
    const fit = () => {
      let named = numbers.length;
      text.style.whiteSpace = "nowrap";
      text.textContent = unreadOn(numbers, named, ofPdf);
      while (named > 1 && text.scrollWidth > text.clientWidth) {
        named -= 1;
        text.textContent = unreadOn(numbers, named, ofPdf);
      }
      // Too narrow for one name even: it wraps rather than being cut.
      if (text.scrollWidth > text.clientWidth) text.style.whiteSpace = "";
    };
    fit();
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(fit);
    observer.observe(text);
    return () => {
      observer.disconnect();
    };
  }, [numbers, ofPdf]);

  return (
    <button
      type="button"
      aria-label={whole}
      onClick={press}
      className="pressable mb-2 flex min-h-tap-target w-full items-center gap-2 rounded-field text-left outline-ink focus-visible:outline-2"
    >
      <span ref={line} className="block min-w-0 flex-1 text-note font-semibold break-keep" />
      <AppIcon name="chevron-down" className="size-small-icon shrink-0 text-ink-2" />
    </button>
  );
}
