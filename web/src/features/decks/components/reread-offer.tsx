"use client";

import { buttonClass } from "@/design/button";
import type { Photo } from "../hooks/use-photo-reading";
import type { useReread } from "../hooks/use-reread";
import { nextMonthStart } from "../photo-allowance";
import { describeRereadFailure } from "../reread";
import type { Told } from "./told";

type Reread = ReturnType<typeof useReread>;

/** That the month's photos to read again are used up, and when there are more. */
export function describeMonthUsed(): string {
  return `이번 달 다시 읽기를 다 썼어요\n${nextMonthStart(new Date())}에 다시 쓸 수 있어요`;
}

/** That [photo] was read again, the one time it can be. */
export function describeAlready({ page }: Photo): string {
  return `이 ${page === undefined ? "사진은" : "쪽은"} 이미 다시 읽었어요`;
}

/**
 * "다시 읽기" under the whole [photo], on its own screen or, [beside] the cards, in one line; why
 * not once it was read again or the month's are used up, and nothing for any other photo that
 * cannot be read again.
 */
export function RereadOffer({
  reread,
  photo,
  disabled,
  beside = false,
  press,
}: {
  reread: Reread;
  photo: Photo;
  disabled: boolean;
  beside?: boolean;
  press: () => void;
}) {
  const can = reread.can(photo);
  if (reread.isAlready(photo))
    return (
      <p className="shrink-0 pt-4 text-center text-note break-keep text-ink-2">
        {describeAlready(photo)}
      </p>
    );
  if (beside)
    return (
      can && (
        <p className="flex shrink-0 flex-wrap items-center justify-center pt-2 text-note text-ink-2">
          글씨를 잘못 읽었나요?
          <button
            type="button"
            disabled={disabled}
            onClick={press}
            className="pressable min-h-tap-target rounded-field px-2 font-semibold text-accent outline-ink focus-visible:outline-2 disabled:text-muted"
          >
            다시 읽기
          </button>
        </p>
      )
    );
  if (!can && !reread.isMonthUsed(photo)) return null;
  return (
    <div className="mx-auto flex w-full max-w-making shrink-0 flex-col gap-3 pt-4">
      <p className="text-center text-note break-keep whitespace-pre-line text-ink-2">
        {can
          ? `글씨를 잘못 읽었다면 ${photo.page === undefined ? "사진을" : "이 쪽을"}\n다시 읽어 카드를 새로 만들어요`
          : describeMonthUsed()}
      </p>
      <button
        type="button"
        disabled={disabled || !can}
        onClick={press}
        className={buttonClass("flat", "flat")}
      >
        다시 읽기
      </button>
    </div>
  );
}

/** What is told of the photo being read again, or else of the last one that was or could not be. */
export function tellReread(
  { rereading, failure, retry, undo, dismiss }: Reread,
  noun: "사진" | "쪽",
): Told | null {
  if (rereading)
    return {
      title: `${noun === "쪽" ? "PDF를" : "사진을"} 다시 읽는 중이에요`,
      notes: [],
      action: null,
    };
  if (failure) {
    const [title = "", ...notes] = describeRereadFailure(failure, noun).split("\n");
    return {
      title,
      notes,
      action: retry ? { label: "다시 시도", press: retry } : { label: "확인", press: dismiss },
    };
  }
  return (
    undo && {
      title: "카드를 새로 만들었어요",
      notes: [],
      action: { label: "되돌리기", press: undo },
    }
  );
}
