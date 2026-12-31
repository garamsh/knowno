"use client";

import type { ReactNode } from "react";

import type { UnreadPlace } from "../unread-place";

import { buttonClass } from "@/design/button";

/** One action of a [PhotoPanel]. */
export type PanelAction = { label: string; press: () => void; disabled?: boolean };

/**
 * Something of the photos the user is told of over the cards: a [picture], what it is, a [note]
 * under it, and what can be done, nothing where the user can do nothing about it.
 */
export function PhotoPanel({
  picture,
  message,
  note,
  actions = [],
}: {
  picture: ReactNode;
  message: string;
  note?: string;
  actions?: PanelAction[];
}) {
  return (
    <div className="mb-3 flex flex-col gap-3 rounded-field bg-surface p-2.5">
      <div className="flex items-center gap-3">
        {picture}
        <p className="min-w-0 flex-1 text-note break-keep">
          <span className="block font-semibold">{message}</span>
          {note && <span className="block whitespace-pre-line text-muted">{note}</span>}
        </p>
      </div>
      {actions.length > 0 && (
        <div className="flex flex-wrap gap-2">
          {actions.map(({ label, press, disabled }) => (
            <button
              key={label}
              type="button"
              disabled={disabled}
              onClick={press}
              className={`${buttonClass("flatTonal", "panel")} min-w-fit flex-1`}
            >
              {label}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

/** Up to two photos, the second over the first, as one [PhotoPanel]'s picture. */
export function PhotoPile({ urls }: { urls: string[] }) {
  return (
    <span aria-hidden className="flex shrink-0">
      {urls.slice(0, 2).map((url, at) => (
        <span
          key={at}
          className={`block h-14.5 w-11.5 rounded-chip bg-hairline bg-cover bg-top ${at > 0 ? "-ml-3.5 ring-2 ring-surface" : ""}`}
          style={{ backgroundImage: `url(${url})` }}
        />
      ))}
    </span>
  );
}

/**
 * The part of the photo at [url] around [place], or its top where the place is not known, in the
 * box [className] sizes; a press [open]s the photo, named [label].
 */
export function PlacePhoto({
  url,
  place,
  label,
  className,
  open,
}: {
  url: string;
  place: UnreadPlace;
  label: string;
  className: string;
  open: () => void;
}) {
  // The place with some of what is around it, as a share of the photo's width, no smaller than a
  // fifth of it; `background-position` counts from the edge, of what the photo has over its box.
  const { x, y, w, h } = place.box ?? { x: 0, y: 0, w: 1, h: 0 };
  const share = Math.min(1, Math.max(0.2, w * 1.4));
  const across = share < 1 ? Math.min(1, Math.max(0, (x + w / 2 - share / 2) / (1 - share))) : 0;
  return (
    <button
      type="button"
      aria-label={label}
      onClick={open}
      className={`${className} shrink-0 cursor-zoom-in rounded-chip bg-hairline bg-no-repeat outline-offset-2 outline-ink focus-visible:outline-2`}
      style={{
        backgroundImage: `url(${url})`,
        backgroundSize: `${String(100 / share)}% auto`,
        backgroundPosition: `${String(100 * across)}% ${String(100 * Math.min(1, y + h / 2))}%`,
      }}
    />
  );
}
