"use client";

import { Undo2 } from "lucide-react";

import { buttonClass } from "@/design/button";

/**
 * What stands in the place of the list's title and right of its note while something is done to the
 * cards, or was: the title, what is said under it, and the one thing to do about it.
 */
export type Told = {
  title: string;
  notes: string[];
  action: { label: string; press: () => void } | null;
};

/**
 * [told]'s action, in text beside the note the cards go into; an undo has its arrow. Where it wraps
 * under the note, its padding hangs out, so that what it draws starts on the note's line.
 */
export function ToldAction({ told, disabled }: { told: Told; disabled: boolean }) {
  const { action } = told;
  const undoes = action?.label === "되돌리기";
  return (
    action && (
      <button
        key={action.label}
        type="button"
        disabled={disabled}
        onClick={action.press}
        className={`${undoes ? "-ml-1.5" : "-ml-1"} ${buttonClass("accentText", "row")}`}
      >
        {undoes && <Undo2 aria-hidden className="size-small-icon shrink-0" />}
        {action.label}
      </button>
    )
  );
}
