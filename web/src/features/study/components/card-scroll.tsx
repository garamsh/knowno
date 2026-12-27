"use client";

import { type ReactNode, type UIEvent, useLayoutEffect, useRef, useState } from "react";

/** The sizes a front steps down through, largest first, the body size last (#635). */
const steps = ["text-front", "text-deck-name", "text-back", "text-card-body"] as const;

/** A size a card's text is drawn in. */
type Step = (typeof steps)[number] | "text-previous-front";

/** Sizes a front steps down through, never none. */
type Steps = readonly [Step, ...Step[]];

/**
 * The longest a front starts at each step but the last, by `faceLength`, as the phone's
 * `StudyStyle.frontSteps` (#635).
 */
const startLengths = [12, 40, 100];

/** The steps a front of [length] characters takes, from the one its length starts at down. */
export function stepsOf(length: number): Steps {
  const start = startLengths.findIndex((longest) => length <= longest);
  const [first = "text-card-body", ...rest] = steps.slice(start < 0 ? -1 : start);
  return [first, ...rest];
}

/**
 * The steps of a previous card's front over its back: [stepsOf]'s, with `text-previous-front` in
 * place of what is larger than `text-back`, as the phone's `StudyStyle.previousFrontStart` (#635).
 */
export function previousStepsOf(length: number): Steps {
  const own = stepsOf(length);
  return own.includes("text-deck-name") ? ["text-previous-front", ...steps.slice(1)] : own;
}

/** The most lines a card's text is centred in; a longer one is start-aligned (ADR 0339). */
const centredLines = 3;

/** How many lines the text inside [node] is laid out in. */
function linesOf(node: Element): number {
  const range = document.createRange();
  range.selectNodeContents(node);
  // jsdom lays nothing out and has no such method.
  if (typeof range.getClientRects !== "function") return 0;
  const rects = [...range.getClientRects()]
    .filter(({ width, height }) => width > 0 && height > 0)
    // By the bottom, so a box of several lines comes after the lines inside it.
    .sort((one, other) => one.bottom - other.bottom);
  let lines = 0;
  let middle = -Infinity;
  for (const { top, bottom } of rects) {
    // A piece of the line before it, such as a bold word, stands over that line's middle.
    if (top < middle) continue;
    lines += 1;
    middle = (top + bottom) / 2;
  }
  return lines;
}

/**
 * The step a card face's [content] takes down [sizes]: the largest at which it fits the scrolling
 * face, `box`, whole, and past the last the face scrolls; whether a text in it, marked
 * `data-card-text`, is `long`, past [centredLines], which starts the whole face's lines at one
 * side; and whether more is below. A new size of the face's `frame` fits it again from the first.
 */
export function useCardStep<Face extends HTMLElement>(sizes: Steps, content: ReactNode) {
  const frame = useRef<Face>(null);
  const box = useRef<Face>(null);
  const [index, setIndex] = useState(0);
  const [more, setMore] = useState(false);
  const [long, setLong] = useState(false);
  // The frame's size the step was fitted to. A resize sets it as well as the step, so the fit runs
  // again where the step was already the largest and setting it alone would render nothing.
  const [frameSize, setFrameSize] = useState("");
  const last = sizes.length - 1;
  const step = sizes[Math.min(index, last)] ?? "text-card-body";

  // Steps down while the content is wider or taller than the face, then reads whether more is
  // below. Runs before paint, so a step that does not fit is never shown.
  useLayoutEffect(() => {
    const face = box.current;
    if (!face) return;
    const overflows = face.scrollHeight > face.clientHeight || face.scrollWidth > face.clientWidth;
    if (overflows && index < last) {
      setIndex(index + 1);
      return;
    }
    const texts = [...face.querySelectorAll("[data-card-text]")];
    setLong(texts.some((text) => linesOf(text) > centredLines));
    setMore(face.scrollHeight - face.scrollTop - face.clientHeight > 1);
  }, [index, last, content, frameSize]);

  // A face of a new size fits its content again from its first step. The frame is watched, not the
  // scrolling face, whose width changes as its own scrollbar comes and goes.
  useLayoutEffect(() => {
    const outer = frame.current;
    if (!outer || typeof ResizeObserver === "undefined") return;
    let width = outer.offsetWidth;
    let height = outer.offsetHeight;
    const observer = new ResizeObserver(() => {
      if (outer.offsetWidth === width && outer.offsetHeight === height) return;
      width = outer.offsetWidth;
      height = outer.offsetHeight;
      setFrameSize(`${String(width)}x${String(height)}`);
      setIndex(0);
    });
    observer.observe(outer);
    return () => {
      observer.disconnect();
    };
  }, []);

  return {
    frame,
    box,
    step,
    long,
    more,
    onScroll: (event: UIEvent<Face>) => {
      const face = event.currentTarget;
      setMore(face.scrollHeight - face.scrollTop - face.clientHeight > 1);
    },
  };
}

/**
 * A card front's content, [length] characters long (`faceLength`), in the largest of the front's
 * sizes from the one its length starts at (#635) at which it fits the face whole, its lines
 * broken only between words: centred up to three lines and start-aligned past them (ADR 0339), and
 * past the body size scrolling inside the face from the top, its bottom edge fading into the surface while more is
 * below (ADR 0123), as the phone's `CardScroll`.
 */
export function CardScroll({ length, children }: { length: number; children: ReactNode }) {
  const { frame, box, step, long, more, onScroll } = useCardStep<HTMLDivElement>(
    stepsOf(length),
    children,
  );
  return (
    <div ref={frame} className="relative flex min-h-0 min-w-0 flex-1">
      <div
        ref={box}
        data-card-step={step}
        onScroll={onScroll}
        className="flex min-h-0 min-w-0 flex-1 overflow-y-auto p-6"
      >
        <div
          data-card-text
          className={`m-auto flex w-full flex-col items-center gap-4 break-keep wrap-break-word ${step} ${
            long ? "text-start" : "text-center"
          }`}
        >
          {children}
        </div>
      </div>
      {more && <CardFade />}
    </div>
  );
}

/** A face's bottom edge fading into the surface while more is below (ADR 0123). */
export function CardFade() {
  return (
    <span
      aria-hidden
      data-card-fade
      className="pointer-events-none absolute inset-x-0 bottom-0 h-8 rounded-b-card bg-linear-to-b from-transparent to-surface"
    />
  );
}
