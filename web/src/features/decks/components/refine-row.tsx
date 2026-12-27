"use client";

import { LoaderCircle } from "lucide-react";

import { buttonClass } from "@/design/button";
import { describeRefinement, didChange } from "../made-cards";
import type { useRefinement } from "../hooks/use-refinement";
import { canAskAgain, describeRefineFailure, describeRefining } from "../refinement";
import type { Told } from "./told";

type Refinement = ReturnType<typeof useRefinement>;

/**
 * The actions that refine the cards, over the list: while one is under way it turns a spinner and
 * the others wait [held], as all do while a photo is read again. Once the cards can be refined no
 * more it says so instead.
 */
export function RefineRow({
  refinement,
  held,
  cards,
  ask,
  more,
  inWords,
}: {
  refinement: Refinement;
  held: boolean;
  /** Whether any included card can be refined. */
  cards: boolean;
  ask: (kind: "easier" | "shorter" | "split") => void;
  more: () => void;
  inWords: () => void;
}) {
  const { refining, usedUp } = refinement;
  if (usedUp && refining === null)
    return (
      <p className="mt-3 rounded-field bg-surface px-4 py-3 text-note">
        <span className="block font-semibold">이 카드들은 더 고칠 수 없어요</span>
        <span className="block text-muted">카드를 누르면 직접 편집할 수 있어요</span>
      </p>
    );
  const asks = (["easier", "shorter", "split"] as const).map((kind) => ({
    kind,
    label: { easier: "더 쉽게", shorter: "짧게", split: "나누기" }[kind],
    can: cards,
    press: () => {
      ask(kind);
    },
  }));
  return (
    <div role="group" aria-label="카드 고치기" className="flex flex-wrap gap-1.5 pt-3">
      {[
        ...asks,
        { kind: "more", label: "더 만들기", can: true, press: more },
        { kind: "text", label: "직접 요청", can: cards, press: inWords },
      ].map(({ kind, label, can, press }) => {
        const running = refining === kind;
        return (
          <button
            key={kind}
            type="button"
            // The one under way keeps the focus its press gave it, which a disabled one would lose.
            aria-disabled={running || undefined}
            disabled={!running && (held || !can)}
            onClick={running ? undefined : press}
            className={
              kind === "text"
                ? `${buttonClass("accentText", "row")} min-[20rem]:ml-auto lg:ml-0`
                : `${buttonClass("flatTonal", "row")} relative`
            }
          >
            {running && (
              <LoaderCircle
                aria-hidden
                className="size-3.5 shrink-0 motion-safe:animate-spin max-[23rem]:absolute"
              />
            )}
            {/* Where the row has no room for both, the spinner stands in the label's place. */}
            <span className={running ? "max-[23rem]:opacity-0" : ""}>{label}</span>
          </button>
        );
      })}
    </div>
  );
}

/** What is told of the refinement under way, or else of the last one; null before any. */
export function tellRefinement(refinement: Refinement): Told | null {
  const { refining, last, refined, usedUp } = refinement;
  if (refining)
    return {
      title: describeRefining(refining),
      notes: [],
      action: { label: "그만하기", press: refinement.stop },
    };
  const failure = usedUp || !last ? null : refinement.failure;
  const failed = failure && last ? describeRefineFailure(failure, last.ask).split("\n") : [];
  // One that did nothing and was stopped, or used the last of them up, leaves the one before it told.
  const about = last && (failure || describeRefinement(last).length > 0) ? last : refined;
  if (!about) return null;
  const [title, ...notes] = [...describeRefinement(about), ...failed];
  if (title === undefined) return null;
  return {
    title,
    notes,
    action:
      refined === about && didChange(about)
        ? { label: "되돌리기", press: refinement.undo }
        : failure && canAskAgain(failure)
          ? { label: "다시 시도", press: refinement.retry }
          : { label: "확인", press: refinement.dismiss },
  };
}
