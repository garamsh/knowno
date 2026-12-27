"use client";

import { Check, CircleAlert } from "lucide-react";
import type { ComponentProps, ReactNode } from "react";

import type { Photo } from "../hooks/use-photo-reading";
import { nameOf } from "../photo-name";

/** What a screen reader hears of where a photo stands. */
function stateWords({ state }: Pick<Photo, "state">): string {
  switch (state.kind) {
    case "waiting":
      return "기다리는 중";
    case "reading":
      return "읽는 중";
    case "read":
      return `카드 ${String(state.cards.length)}장`;
    case "failed":
      return "읽지 못함";
  }
}

/**
 * Several photos in a row that scrolls sideways, each small under its number, or under a mark once
 * it is read or failed while [marked]; the one [shown] large elsewhere has a ring, and a press
 * shows another.
 */
export function PhotoStrip({
  photos,
  shown,
  show,
  marked = false,
  drag,
  end,
}: {
  photos: Pick<Photo, "id" | "url" | "state" | "page">[];
  shown: string;
  show: (photo: string) => void;
  marked?: boolean;
  /** What lets each photo be dragged to another place, given that place. */
  drag?: (at: number) => ComponentProps<"li">;
  /** What stands after the last photo. */
  end?: ReactNode;
}) {
  return (
    // Room for the ring around the photos.
    <ul className="flex shrink-0 gap-2 overflow-x-auto px-1.5 py-2">
      {photos.map((photo, at) => {
        const kind = marked ? photo.state.kind : "waiting";
        return (
          <li
            key={photo.id}
            {...drag?.(at)}
            className="shrink-0 select-none data-dragged:opacity-60"
          >
            <button
              type="button"
              aria-pressed={photo.id === shown}
              aria-label={[nameOf(photo, at), ...(marked ? [stateWords(photo)] : [])].join(", ")}
              onClick={() => {
                show(photo.id);
              }}
              className={`relative block h-19.5 w-15 overflow-hidden rounded-chip bg-hairline bg-cover bg-top outline-offset-2 outline-accent focus-visible:outline-2 focus-visible:outline-ink aria-pressed:outline-3 ${drag || end ? "lg:h-31 lg:w-24" : ""}`}
              style={{ backgroundImage: `url(${photo.url})` }}
            >
              {kind === "read" || kind === "failed" ? (
                // White over the scrim in both themes, as on the hero.
                <span className="absolute inset-0 flex items-center justify-center bg-scrim text-on-hero">
                  {kind === "read" ? <Check aria-hidden /> : <CircleAlert aria-hidden />}
                </span>
              ) : (
                <span
                  aria-hidden
                  className="absolute top-1 left-1 flex h-5.5 min-w-5.5 items-center justify-center rounded-full bg-ink px-1 text-section text-on-ink"
                >
                  {photo.page ?? at + 1}
                </span>
              )}
            </button>
          </li>
        );
      })}
      {end}
    </ul>
  );
}

/** A photo filling the room it is given, from its top; a press [open]s it whole, named [label]. */
export function LargePhoto({ url, label, open }: { url: string; label: string; open: () => void }) {
  return (
    <button
      type="button"
      aria-label={label}
      onClick={open}
      className="min-h-large-photo-min w-full flex-1 cursor-zoom-in rounded-button bg-hairline bg-cover bg-top outline-offset-2 outline-ink focus-visible:outline-2"
      style={{ backgroundImage: `url(${url})` }}
    />
  );
}
