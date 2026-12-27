"use client";

import { type ComponentProps, useEffect, useRef, useState } from "react";

/** How far a mouse moves before a press becomes a drag. */
const slop = 6;
/** How long a finger rests on an item before it drags it, so that a swipe still scrolls the row. */
const holdMs = 250;

/** An item of a row whose order can be changed, and whether it is being dragged. */
type Place = ComponentProps<"li"> & { "data-place": ""; "data-dragged"?: true };

/** Lets the items of a row be dragged to another place, which [move] puts them in as they pass it. */
export function useDragOrder(move: (from: number, to: number) => void): (at: number) => Place {
  const [dragged, setDragged] = useState<number | null>(null);
  const release = useRef<(() => void) | null>(null);
  // Set from the start of a drag until the click that ends it has passed.
  const wasDragged = useRef(false);
  // A drag goes on over the renders its own moves cause.
  const latest = useRef(move);
  useEffect(() => {
    latest.current = move;
  });
  useEffect(
    () => () => {
      release.current?.();
    },
    [],
  );

  function press(at: number, item: HTMLElement, x: number, mouse: boolean) {
    release.current?.();
    const row = item.parentElement;
    const listening = new AbortController();
    const { signal } = listening;
    let from = at;
    let dragging = false;
    const begin = () => {
      dragging = true;
      wasDragged.current = true;
      setDragged(from);
    };
    const hold = mouse ? undefined : setTimeout(begin, holdMs);
    const end = () => {
      clearTimeout(hold);
      listening.abort();
      release.current = null;
      setDragged(null);
      setTimeout(() => {
        wasDragged.current = false;
      });
    };
    release.current = end;
    window.addEventListener(
      "pointermove",
      (event) => {
        if (!dragging) {
          if (Math.abs(event.clientX - x) <= slop) return;
          // A finger that moves before it rested scrolls the row.
          if (!mouse) {
            end();
            return;
          }
          begin();
        }
        const places = Array.from(row?.children ?? []);
        const to = places.findIndex((place) => {
          const box = place.getBoundingClientRect();
          return (
            place.hasAttribute("data-place") &&
            event.clientX >= box.left &&
            event.clientX < box.right
          );
        });
        if (to < 0 || to === from) return;
        latest.current(from, to);
        from = to;
        setDragged(to);
      },
      { signal },
    );
    window.addEventListener("pointerup", end, { signal });
    window.addEventListener("pointercancel", end, { signal });
    // The finger that drags an item does not scroll the row under it.
    window.addEventListener(
      "touchmove",
      (event) => {
        if (dragging) event.preventDefault();
      },
      { signal, passive: false },
    );
  }

  return (at) => ({
    "data-place": "",
    "data-dragged": dragged === at || undefined,
    onPointerDown: (event) => {
      if (event.button === 0)
        press(at, event.currentTarget, event.clientX, event.pointerType === "mouse");
    },
    onClickCapture: (event) => {
      // The click that ends a drag chooses nothing.
      if (!wasDragged.current) return;
      event.preventDefault();
      event.stopPropagation();
    },
  });
}
