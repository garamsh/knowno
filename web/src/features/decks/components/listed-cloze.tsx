"use client";

import { type ReactNode, useLayoutEffect, useRef, useState } from "react";

import type { Block } from "@/design/markup-engine";
import { type ClozeSpan, MarkupText } from "@/design/markup-text";

/**
 * How many words before its first blank a cloze keeps, as the phone's `listedLeads`: all of them,
 * then fewer until the blank shows.
 */
const leads = [undefined, 8, 4, 2, 0];

/**
 * A cloze in a card list's row, cut at eight lines, each blank drawn by [cloze]. Where its first blank
 * would end past them, it starts after "…" at the most words of [leads] before that blank at which
 * the blank shows. A new width fits it again from its start.
 */
export function ListedCloze({
  document,
  cloze,
}: {
  document: Block[];
  cloze: (span: ClozeSpan) => ReactNode;
}) {
  const text = useRef<HTMLSpanElement>(null);
  const [index, setIndex] = useState(0);
  const [width, setWidth] = useState(0);

  // Runs before paint, so a start at which the blank is cut is never shown.
  useLayoutEffect(() => {
    if (text.current && index < leads.length - 1 && cutsBlank(text.current)) setIndex(index + 1);
  }, [index, width]);

  useLayoutEffect(() => {
    const node = text.current;
    if (!node || typeof ResizeObserver === "undefined") return;
    let last = node.offsetWidth;
    const observer = new ResizeObserver(() => {
      if (node.offsetWidth === last) return;
      last = node.offsetWidth;
      setWidth(last);
      setIndex(0);
    });
    observer.observe(node);
    return () => {
      observer.disconnect();
    };
  }, []);

  return (
    <span ref={text} aria-hidden className="line-clamp-8 break-keep">
      <MarkupText document={document} cloze={cloze} lead={leads[index]} />
    </span>
  );
}

/** Whether the first blank in [text] ends past its last shown line, or under that line's "…". */
function cutsBlank(text: HTMLElement): boolean {
  const end = [...(text.querySelector("[data-blank]")?.getClientRects() ?? [])].at(-1);
  if (!end) return false;
  const shown = text.getBoundingClientRect();
  if (end.bottom > shown.bottom + 1) return true;
  const ellipsis = text.scrollHeight > text.clientHeight && end.bottom + end.height > shown.bottom;
  return ellipsis && end.right + end.height > shown.right;
}
