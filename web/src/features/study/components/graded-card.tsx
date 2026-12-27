"use client";

import type { ReactNode, Ref } from "react";

import { AppIcon } from "@/design/app-icon";
import { Chip } from "@/design/chip";

import type { Answer } from "../answer-write";
import { useSwipe } from "../hooks/use-swipe";
import type { PreviousAnswer } from "../session";
import { CardFade, previousStepsOf, stepsOf, useCardStep } from "./card-scroll";

/**
 * Each grade's name, the line a previous card takes in it, the mark at that card's corner in its
 * line's colour, and its chip's tone and icon.
 */
export const grades = {
  know: {
    name: "안다",
    line: "border-know-line text-know-line",
    mark: "M2.4 9.8L6.8 14L15.6 4.4",
    tone: "know",
    icon: "check",
  },
  dontKnow: {
    name: "모른다",
    line: "border-dont-know-line text-dont-know-line",
    mark: "M4 4L14 14M14 4L4 14",
    tone: "dontKnow",
    icon: "close",
  },
} as const;

/** An answered card as the stack shows it: its card, its answer, and whether it was changed. */
type Graded = Pick<PreviousAnswer, "card" | "answer"> & { changed?: boolean };

/**
 * What a screen reader reads for an answered card: its sides, a whole card's front with its
 * blanks as "빈칸", and its grade.
 */
export function answerLabel(answer: Graded): string {
  const front = answer.card.whole?.spokenFront ?? answer.card.text.front;
  const changed = answer.changed ? ". 수정됨" : "";
  return `앞면: ${front}. 뒷면: ${answer.card.text.back}. 응답: ${grades[answer.answer].name}${changed}`;
}

/**
 * What a screen reader reads for the previous card: "방금 본 카드" and its grade first, then its
 * sides, as on the phone (ADR 0151).
 */
function previousLabel(answer: Graded): string {
  const front = answer.card.whole?.spokenFront ?? answer.card.text.front;
  const changed = answer.changed ? ". 수정됨" : "";
  return `방금 본 카드, ${grades[answer.answer].name}. 앞면: ${front}. 뒷면: ${answer.card.text.back}${changed}`;
}

/**
 * A previous card's face (ADR 0151, ADR 0339): [front] over [back], or a whole card's one face as
 * [front], in one column centred down the card by auto margins, on the surface inside a 2.5 px line
 * in [answer]'s colour, with [answer]'s mark at the top right, which carries no name: the card's
 * own label says it. The front, [length] characters long (`faceLength`), takes the largest of its
 * sizes at which the face fits whole, as the current card's does (#635), and the back is never
 * larger. Both are centred, or both start-aligned once either is past three lines. Past the body
 * size it scrolls inside from its top, so a long answer is never cut, its bottom edge fading while
 * more is below; its sides are inset clear of the mark, or its top is in a window as narrow as a phone's at
 * 200%, where the sides' insets would leave no room for a word.
 */
export function GradedFace({
  answer,
  length,
  front,
  back,
  className = "",
}: {
  answer: Answer;
  length: number;
  front: ReactNode;
  back?: ReactNode;
  className?: string;
}) {
  const { frame, box, step, long, more, onScroll } = useCardStep<HTMLSpanElement>(
    back === undefined ? stepsOf(length) : previousStepsOf(length),
    front,
  );
  const under = step === "text-card-body" ? step : "text-previous-back";
  return (
    <span
      ref={frame}
      className={`relative flex size-full overflow-hidden rounded-previous border-[2.5px] bg-surface shadow-none ${grades[answer].line} ${className}`}
    >
      <span
        ref={box}
        data-card-step={step}
        onScroll={onScroll}
        className={`flex min-h-0 min-w-0 flex-1 flex-col overflow-y-auto px-11 py-4 max-[15rem]:px-4 max-[15rem]:pt-10 lg:py-6 ${long ? "text-start" : "text-center"}`}
      >
        <span data-card-text className={`mt-auto ${step} break-keep wrap-break-word text-ink`}>
          {front}
        </span>
        {back !== undefined && (
          <span data-card-text className={`mt-1 ${under} break-keep wrap-break-word text-ink-2`}>
            {back}
          </span>
        )}
        <span aria-hidden className="mb-auto" />
      </span>
      {more && <CardFade />}
      <svg
        aria-hidden
        data-testid="grade-mark"
        viewBox="-0.5 -0.5 20 20"
        className="pointer-events-none absolute top-4.5 right-4.5 size-5"
      >
        <path
          d={grades[answer].mark}
          fill="none"
          stroke="currentColor"
          strokeWidth={3.2}
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      </svg>
    </span>
  );
}

/**
 * A grade's chip, its mark and its word, beside an answer in the whole card's dialog and the
 * session's list. A previous card shows its grade by its line and mark (ADR 0339).
 */
export function GradeChip({ answer }: { answer: Answer }) {
  const { name, tone, icon } = grades[answer];
  return (
    <span aria-hidden>
      <Chip tone={tone} leading={<AppIcon name={icon} className="size-3" />}>
        {name}
      </Chip>
    </span>
  );
}

/** The card's tilt, in radians, per pixel of swipe, as on the phone. */
export const tiltPerPixel = 0.0006;

/** Each answer's tint behind a card moved toward it, on the side the card leaves bare. */
export const answerTints = {
  know: "justify-start bg-tint-green text-on-know-tint",
  dontKnow: "justify-end bg-tint-red text-on-dont-know-tint",
} as const;

/** What a swipe toward an answer shows behind the previous card. */
const reveals = {
  know: { text: "안다로 바꿔요", tint: answerTints.know },
  dontKnow: { text: "모른다로 바꿔요", tint: answerTints.dontKnow },
} as const;

/**
 * The card answered just before the current one ([GradedFace]): its front over its back, or a whole
 * card with its blanks filled, its grade by its line and mark, with no chip: its accessible name
 * names the grade first. A click opens the whole card. A horizontal touch swipe ([useSwipe]) follows the
 * finger, shows the answer it would give behind it, and toward the other answer changes to it; a
 * vertical one scrolls the card where it is taller, and the page otherwise. Without [onRedecide] it is not changed from here, and [label] names it
 * above its sides.
 */
export function GradedCard({
  answer,
  onRedecide,
  onOpen,
  openRef,
  label,
}: {
  answer: Graded;
  onRedecide?: (answer: Answer) => void;
  onOpen: () => void;
  openRef?: Ref<HTMLButtonElement>;
  label?: string;
}) {
  const { offset, dragging, toward, handlers, endsSwipe } = useSwipe({
    held: answer.answer,
    onCommit: onRedecide,
  });
  const reveal = toward !== null && toward !== answer.answer ? reveals[toward] : null;

  return (
    <article
      aria-label={label ? `${label}. ${answerLabel(answer)}` : previousLabel(answer)}
      {...handlers}
      className="relative flex w-full touch-pan-y"
    >
      {reveal && (
        <div
          aria-hidden
          className={`absolute inset-0 flex items-center rounded-previous px-5 text-secondary font-bold ${reveal.tint}`}
        >
          {reveal.text}
        </div>
      )}
      <button
        ref={openRef}
        type="button"
        aria-label="카드 전체 보기"
        aria-haspopup="dialog"
        onClick={() => {
          if (endsSwipe()) return;
          onOpen();
        }}
        style={{
          transform: `translateX(${String(offset)}px) rotate(${String(offset * tiltPerPixel)}rad)`,
        }}
        className={`pressable relative flex w-full rounded-previous focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink ${dragging ? "" : "motion-safe:transition-transform motion-safe:duration-300"}`}
      >
        {label && (
          <span aria-hidden className="absolute bottom-3 left-4 z-10 text-micro text-muted">
            {label}
          </span>
        )}
        {answer.card.whole ? (
          <GradedFace
            answer={answer.answer}
            length={answer.card.frontLength}
            front={answer.card.whole.filled}
          />
        ) : (
          <GradedFace
            answer={answer.answer}
            length={answer.card.frontLength}
            front={answer.card.sides?.front ?? answer.card.text.front}
            back={answer.card.sides?.back ?? answer.card.text.back}
          />
        )}
      </button>
    </article>
  );
}
