import { field } from "@/supabase/row";

/** A part of a photo, as shares of its width and height from its top left. */
export type PhotoBox = { x: number; y: number; w: number; h: number };

/**
 * A place on a photo the model could not read, in the service's words, and where it is; no box
 * where the service does not trust the place it was told, when the photo is shown whole.
 */
export type UnreadPlace = { line: string; kind: string; box: PhotoBox | null };

/** The places [value] lists, without what is none. */
export function parseUnread(value: unknown): UnreadPlace[] {
  if (!Array.isArray(value)) return [];
  return value.flatMap((place: unknown) => {
    const line = field(place, "line");
    const kind = field(place, "kind");
    if (typeof line !== "string" || !line.trim() || typeof kind !== "string" || !kind.trim())
      return [];
    return [{ line, kind, box: parseBox(field(place, "box")) }];
  });
}

/** The box [value] names, cut to the photo; null for one outside it or none. */
function parseBox(value: unknown): PhotoBox | null {
  const [x, y, w, h] = ["x", "y", "w", "h"].map((key) => field(value, key));
  if (typeof x !== "number" || typeof y !== "number") return null;
  if (typeof w !== "number" || typeof h !== "number") return null;
  if (!(x >= 0 && y >= 0 && w > 0 && h > 0 && x < 1 && y < 1)) return null;
  return { x, y, w: Math.min(w, 1 - x), h: Math.min(h, 1 - y) };
}
