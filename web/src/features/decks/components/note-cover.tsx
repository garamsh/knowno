import { type Cover, coverOf } from "../cover";
import type { Deck } from "../library";
import { CoverTile } from "./cover-tile";

/**
 * [deck]'s cover as `CoverTile` draws it, or [cover] in its place, or the photo of a note that
 * holds one of before the covers (ADR 0325), over the cover drawn while the photo is read and
 * where it cannot be. Hidden from screen readers, beside the name.
 */
export function NoteCover({
  deck,
  cover = coverOf(deck),
  painted,
  from,
  size = "size-cover",
}: {
  deck: Pick<Deck, "id" | "name" | "icon" | "imageUrl">;
  cover?: Cover;
  painted: number;
  from?: number;
  size?: string;
}) {
  const tile = <CoverTile cover={cover} painted={painted} from={from} size={size} />;
  if (!deck.imageUrl) return tile;
  return (
    <span aria-hidden className="relative block shrink-0 overflow-hidden rounded-cover">
      {tile}
      <span
        className="absolute inset-0 bg-cover bg-center"
        style={{ backgroundImage: `url("${deck.imageUrl}")` }}
      />
    </span>
  );
}
