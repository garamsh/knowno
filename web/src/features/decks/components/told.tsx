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

/** [told]'s action, in text beside the note the cards go into; an undo has its arrow. */
export function ToldAction({ told }: { told: Told }) {
  const { action } = told;
  return (
    action && (
      <button
        key={action.label}
        type="button"
        onClick={action.press}
        className={buttonClass("accentText", "row")}
      >
        {action.label === "되돌리기" && <Undo2 aria-hidden className="size-small-icon shrink-0" />}
        {action.label}
      </button>
    )
  );
}
