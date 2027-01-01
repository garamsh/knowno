"use client";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { RidgeGrass } from "@/design/home-grass";
import { PlusLink } from "@/design/plus-link";
import { Sheet } from "@/design/sheet";

/** The meadow's width under the mascot, and the days of grass drawn on it. */
const meadowWidth = 288;
const meadowDays = 14;

/** What an account without 플러스 is shown where 시험 모드 would open. */
export function ExamPlus({ close }: { close: () => void }) {
  return (
    <Sheet
      title="시험에 맞춰 공부해 볼까요?"
      description="플러스를 구독하면 쓸 수 있어요"
      close={close}
    >
      <div className="flex flex-col gap-2 pt-3 pb-2">
        <div aria-hidden className="relative mx-auto flex w-72 max-w-full justify-center">
          <Mascot expression="happy" className="relative z-10 size-mascot-hero" />
          <div className="absolute inset-x-0 bottom-2 h-0">
            <RidgeGrass width={meadowWidth} height={0} days={meadowDays} growing={false} />
          </div>
        </div>
        <PlusLink close={close} className={`${buttonClass("primary", "cta")} w-full`} />
        <button type="button" onClick={close} className={`${buttonClass("text", "header")} w-full`}>
          닫기
        </button>
      </div>
    </Sheet>
  );
}
