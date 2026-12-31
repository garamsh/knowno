"use client";

import { AppIcon } from "@/design/app-icon";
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
  ask: (kind: "shorter" | "split") => void;
  /** Null where no more is made of the list, which then offers none. */
  more: (() => void) | null;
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
  const actions = [
    ...(["shorter", "split"] as const).map((kind) => ({
      kind,
      label: { shorter: "짧게", split: "나누기" }[kind],
      can: cards,
      press: () => {
        ask(kind);
      },
    })),
    ...(more ? [{ kind: "more", label: "더 만들기", can: true, press: more }] : []),
    { kind: "text", label: "직접 요청", can: cards, press: inWords },
  ];
  // Each as wide as the others: on one line where they fit, else two to a line.
  const line = more
    ? "@min-[20rem]:grid-cols-4 lg:max-w-118"
    : "@min-[16rem]:grid-cols-3 lg:max-w-88";
  return (
    <div className="@container pt-3">
      <div
        role="group"
        aria-label="카드 고치기"
        className={`grid gap-2 @min-[9rem]:grid-cols-2 ${line}`}
      >
        {actions.map(({ kind, label, can, press }) => {
          const running = refining === kind;
          return (
            <button
              key={kind}
              type="button"
              // The one under way keeps the focus its press gave it, which a disabled one would lose.
              aria-disabled={running || undefined}
              disabled={!running && (held || !can)}
              onClick={running ? undefined : press}
              className={`${buttonClass("flatTonal", "row")} relative`}
            >
              {running && (
                <AppIcon name="reading" className="size-3.5 shrink-0 @max-[28rem]:absolute" />
              )}
              {/* Where a button has no room for both, the spinner stands in the label's place. */}
              <span className={running ? "@max-[28rem]:opacity-0" : ""}>{label}</span>
            </button>
          );
        })}
      </div>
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
