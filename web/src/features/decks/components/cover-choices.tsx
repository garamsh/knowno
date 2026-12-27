"use client";

import { type Cover, coverNames, covers } from "../cover";
import { CoverTile } from "./cover-tile";

/**
 * The covers a note can have, four to a row, or as many as fit, and painted whole, as 새 노트 and 노트 꾸미기 offer
 * them in a sheet and the phone's `CoverChoices` does: [selected], where one is, ringed, and a
 * press handing its cover to [choose].
 */
export function CoverChoices({
  selected,
  choose,
  disabled = false,
}: {
  selected: Cover | null;
  choose: (cover: Cover) => void;
  disabled?: boolean;
}) {
  return (
    <div
      role="group"
      aria-label="표지"
      className="grid grid-cols-[repeat(auto-fill,minmax(max(calc(var(--spacing-cover-choice)+--spacing(2)),25%),1fr))] justify-items-center gap-y-3"
    >
      {covers.map((cover) => (
        <button
          type="button"
          key={cover}
          aria-label={coverNames[cover]}
          aria-pressed={selected === cover}
          disabled={disabled}
          onClick={() => {
            choose(cover);
          }}
          className="cursor-pointer rounded-field p-0.5 outline-3 outline-transparent focus-visible:outline-ink aria-pressed:outline-accent aria-pressed:focus-visible:outline-ink"
        >
          <CoverTile cover={cover} painted={1} size="size-cover-choice" />
        </button>
      ))}
    </div>
  );
}
