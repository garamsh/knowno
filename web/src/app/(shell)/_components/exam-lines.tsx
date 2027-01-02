import type { ReactNode } from "react";

import { sceneClear } from "@/design/home-scene-clear";
import { examCountdown } from "@/features/study";

/**
 * 홈's line under the day's goal with, while an exam is on, how far off it is under it; on a small
 * phone the two share a line, so "공부하기" stays on screen.
 */
export function ExamLines({ days, children }: { days: number | null; children: ReactNode }) {
  // The box stays with no exam on, so a sheet opened from inside it outlives the exam.
  return (
    <div className="flex flex-col items-center low:flex-row low:flex-wrap low:justify-center low:gap-x-1">
      {children}
      {days !== null && (
        <p {...sceneClear} className="text-body break-keep">
          <span aria-hidden className="hidden low:[p:not(:empty)+p>&]:inline">
            ·{" "}
          </span>
          {examCountdown(days)}
        </p>
      )}
    </div>
  );
}
