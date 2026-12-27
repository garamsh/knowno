"use client";

import { type Cover, coverNames, covers } from "../cover";
import { CoverTile } from "./cover-tile";

/**
 * The covers a note can have, as the phone's `CoverChoices` and 노트 꾸미기 and 새 노트 offer them:
 * "표지", every one painted whole, [selected] ringed, a choice handing its cover to [pick].
 */
export function CoverChoices({
  selected,
  pick,
  disabled,
}: {
  selected: Cover;
  pick: (cover: Cover) => void;
  disabled: boolean;
}) {
  return (
    <fieldset
      disabled={disabled}
      className="flex flex-col gap-3 rounded-group bg-surface px-4 py-4"
    >
      <legend className="float-left text-caption text-muted">표지</legend>
      <div className="clear-left grid grid-cols-[repeat(auto-fill,minmax(64px,1fr))] justify-items-center gap-2">
        {covers.map((cover) => (
          <label
            key={cover}
            className="relative cursor-pointer rounded-field border-2 border-transparent p-0.5 has-checked:border-accent has-focus-visible:outline-2 has-focus-visible:outline-ink"
          >
            <input
              type="radio"
              name="cover"
              value={cover}
              aria-label={coverNames[cover]}
              checked={selected === cover}
              onChange={() => {
                pick(cover);
              }}
              className="sr-only"
            />
            <CoverTile cover={cover} painted={1} size="size-cover" />
          </label>
        ))}
      </div>
    </fieldset>
  );
}
