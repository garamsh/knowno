"use client";

import { useEffect, useRef, useState } from "react";

import type { Block } from "../authoring";
import { builtCells, cellDraft, encodeCells } from "../authoring";
import { parseCells } from "../card-content";

import { buttonClass } from "@/design/button";
import { useMarkupReady } from "@/design/use-markup-ready";
import { AuthoringScreen } from "./authoring-sheet";
import { CellFields } from "./cell-fields";
import { firstField } from "./editing";

/**
 * "카드 편집" over a made card that stands as its 칸, [blocks]: a table or cloze card, or one that
 * was refined. "완료" hands [done] the 칸 edited, "빼기" leaves the card out where it can be
 * [leaveOut], and closing applies none, as in [CardEditSheet].
 */
export function MadeCardEditor({
  blocks,
  done,
  leaveOut,
  close,
}: {
  blocks: Block[];
  done: (blocks: Block[]) => void;
  leaveOut?: () => void;
  close: () => void;
}) {
  // The fields read card text through the engine, so they open once its module has loaded.
  const ready = useMarkupReady();
  const [drafts, setDrafts] = useState(() =>
    (parseCells(blocks) ?? []).flatMap((cell) =>
      cell.kind === "unknown" ? [] : [cellDraft(cell)],
    ),
  );
  const [showErrors, setShowErrors] = useState(false);
  // Counts the refused presses, so each one focuses its problem once drawn.
  const [refused, setRefused] = useState(0);
  const form = useRef<HTMLDivElement>(null);
  const built = builtCells(drafts);
  useEffect(() => {
    if (refused === 0) return;
    const alert = form.current?.querySelector("[role=alert]");
    firstField(alert?.closest("[data-cell]") ?? null)?.focus();
  }, [refused]);
  return (
    <AuthoringScreen
      title="카드 편집"
      close={close}
      actions={
        <div className="flex flex-col gap-3">
          {leaveOut && (
            <button type="button" onClick={leaveOut} className={buttonClass("flat", "flat")}>
              빼기
            </button>
          )}
          <button
            type="button"
            onClick={() => {
              if (built.cells) done(encodeCells(built.cells));
              else {
                setShowErrors(true);
                setRefused((count) => count + 1);
              }
            }}
            className={buttonClass("primary", "cta")}
          >
            완료
          </button>
        </div>
      }
    >
      <div ref={form}>
        {ready && <CellFields drafts={drafts} showErrors={showErrors} change={setDrafts} />}
      </div>
      {showErrors && built.message && (
        <p role="alert" className="mt-2 px-1 text-caption text-dont-know-text">
          {built.message}
        </p>
      )}
    </AuthoringScreen>
  );
}
