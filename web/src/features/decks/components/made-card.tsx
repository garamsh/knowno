"use client";

import { useMemo } from "react";

import type { Block } from "../authoring";
import { describeContent, holdsBlank, parseCells, sidesOf } from "../card-content";
import { SideBySide } from "./side-by-side";
import { SideText } from "./side-text";
import { WholeCard } from "./whole-card";

/**
 * One made card of [blocks]: its front, a line, and its answer right of it, each wrapping in its
 * own column in lines of like length, the shorter in the middle of the longer, or a table or cloze card whole. Where the list holds only a few letters a column, a
 * window narrow for its text size, every card stacks its sides alike. One just [changed] is on the
 * tint; one left out has no fill and says why, with the way back in. A press edits it.
 */
export function MadeCard({
  blocks,
  included,
  inDeck,
  changed,
  include,
  edit,
}: {
  blocks: Block[];
  included: boolean;
  /** Whether the chosen deck holds the card already. */
  inDeck: boolean;
  /** Whether the last refinement made or changed it. */
  changed: boolean;
  include: () => void;
  edit: () => void;
}) {
  // Read once while the card stays as it is: a list of many is drawn again at each change of one.
  const { name, answer, whole, asked, answered } = useMemo(() => {
    const cells = parseCells(blocks) ?? [];
    const { front, back } = sidesOf(cells);
    return {
      name: describeContent(front),
      answer: describeContent(back),
      whole: holdsBlank(cells) && <WholeCard blocks={front} revealed inRow />,
      asked: <SideText blocks={front} />,
      answered: <SideText blocks={back} />,
    };
  }, [blocks]);
  const state = inDeck ? "이미 노트에 있어요" : included ? null : "추가하지 않아요";
  const fill = !included
    ? "border border-line text-muted"
    : changed
      ? "bg-brand-tint"
      : "bg-surface";
  return (
    <li className={`mb-2 min-w-0 overflow-hidden rounded-field ${fill}`}>
      <button
        type="button"
        aria-label={[name, answer, state, changed && "방금 바뀐 카드", "편집"]
          .filter(Boolean)
          .join(", ")}
        onClick={edit}
        className="pressable block min-h-card-row w-full px-4 py-3.5 text-left break-keep outline-ink focus-visible:outline-2 focus-visible:-outline-offset-2"
      >
        {whole ? (
          <span className="block overflow-x-auto">{whole}</span>
        ) : (
          <SideBySide
            front={asked}
            back={answered}
            line={changed && included ? "border-line-on-tint" : "border-line"}
            className="text-balance wrap-anywhere whitespace-pre-line"
          />
        )}
      </button>
      {state && (
        <div className="flex min-h-tap-target items-center justify-between pl-4 text-note text-muted">
          <span aria-hidden>{state}</span>
          {!included && (
            <button
              type="button"
              aria-label={`${name} 넣기`}
              onClick={include}
              className="pressable min-h-tap-target px-4 font-semibold text-accent"
            >
              넣기
            </button>
          )}
        </div>
      )}
    </li>
  );
}
