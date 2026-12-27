import type { CSSProperties } from "react";

import { type Cover, coverColumn, coverLine } from "../cover";

/**
 * A note's cover, sized by [size], with [painted] of its drawing's area painted from the left, 0 to
 * 1, as the app's `CoverTile` draws it (ADR 0325). Every cover of a page draws from the one file
 * `--covers` names, in the page's theme. Hidden from screen readers: the words beside it say how
 * far the note has come.
 *
 * Given [from], less than [painted], the paint spreads once from there to [painted], at once under
 * reduced motion; every other change is at once.
 */
export function CoverTile({
  cover,
  painted,
  from,
  size,
}: {
  cover: Cover;
  painted: number;
  from?: number;
  size: string;
}) {
  const spreads = from !== undefined && from < painted;
  const style = {
    "--cover-column": coverColumn(cover),
    "--cover-line": coverLine(cover, painted),
    ...(spreads && { "--cover-from": coverLine(cover, from) }),
  } as CSSProperties;
  return (
    <span
      aria-hidden
      className={`cover relative block shrink-0 overflow-hidden rounded-cover ${size}`}
      style={style}
    >
      <span
        key={spreads ? from : undefined}
        className={`cover-painted absolute inset-0 ${spreads ? "cover-spread" : ""}`}
      />
    </span>
  );
}
