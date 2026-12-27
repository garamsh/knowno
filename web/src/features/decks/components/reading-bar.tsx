"use client";

import { LoaderCircle } from "lucide-react";

/** Photos still being read, [label] saying how many are, and "그만하기" where it can [stop]. */
export function ReadingBar({ label, stop }: { label: string; stop: (() => void) | null }) {
  return (
    <div className="mb-3 flex min-h-bar flex-wrap items-center justify-between rounded-field bg-surface pl-4 text-note">
      <p role="status" className="flex items-center gap-3 py-3 pr-4">
        <LoaderCircle
          aria-hidden
          className="size-small-icon shrink-0 text-accent motion-safe:animate-spin"
        />
        {label}
      </p>
      {stop && (
        <button
          type="button"
          onClick={stop}
          className="pressable ml-auto min-h-tap-target min-w-tap-target px-4 font-bold text-accent"
        >
          그만하기
        </button>
      )}
    </div>
  );
}
