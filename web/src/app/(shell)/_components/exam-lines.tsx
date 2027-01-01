import type { ReactNode } from "react";

import { sceneClear } from "@/design/home-scene-clear";
import { examCountdown } from "@/features/study";

/**
 * 홈's line under the day's goal with, while an exam is on, how far off it is under it; on a short
 * screen the two share a line, so "공부하기" stays on screen.
 */
export function ExamLines({ days, children }: { days: number | null; children: ReactNode }) {
  if (days === null) return children;
  return (
    <div className="flex flex-col items-center short:flex-row short:flex-wrap short:justify-center short:gap-x-1">
      {children}
      <p {...sceneClear} className="text-body break-keep">
        <span aria-hidden className="hidden short:[p:not(:empty)+p>&]:inline">
          ·{" "}
        </span>
        {examCountdown(days)}
      </p>
    </div>
  );
}
