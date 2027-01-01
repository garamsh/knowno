"use client";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { HomeGrass } from "@/design/home-grass";
import { PlusLink } from "@/design/plus-link";
import { Sheet } from "@/design/sheet";

/** The days of grass grown on the meadow under the mascot. */
const meadowDays = 14;

/** What an account without 플러스 is shown where 시험 모드 would open. */
export function ExamPlus({ close }: { close: () => void }) {
  return (
    <Sheet
      title="시험에 맞춰 공부해 볼까요?"
      description="플러스를 구독하면 쓸 수 있어요"
      close={close}
    >
      <div className="pt-3">
        <Mascot expression="happy" className="relative z-10 mx-auto -mb-3 size-mascot-hero" />
        {/* The meadow of 홈's ground, under the mascot's feet and the actions. */}
        <div className="relative isolate -mx-gutter flex flex-col gap-2 px-gutter pt-4 pb-2">
          <HomeGrass days={meadowDays} className="inset-x-0 -bottom-4" />
          <div data-grass-clear className="flex flex-col gap-2">
            <PlusLink close={close} className={`${buttonClass("primary", "cta")} w-full`} />
            <button
              type="button"
              onClick={close}
              className={`${buttonClass("text", "header")} w-full`}
            >
              닫기
            </button>
          </div>
        </div>
      </div>
    </Sheet>
  );
}
