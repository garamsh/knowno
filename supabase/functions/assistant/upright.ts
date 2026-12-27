/**
 * A photo that lies on its side set upright (ADR 0297): the reading model says which edge the top of
 * the page points to, and the photo is sent again with the Exif orientation that shows it upright,
 * its pixels untouched.
 */

/** The edge of a photo that the top of its page points to, or that the model could not tell. */
export type Lies = "top" | "right" | "bottom" | "left" | "unsure";

/** Asked at the end of a read's instructions; `liesAs` takes the line it asks for off the reading. */
export const LYING_RULE =
  `Begin with one line saying how the photo lies, which the app takes off: "Top edge: top", "Top edge: right", "Top edge: bottom", "Top edge: left" or "Top edge: unsure". Name the edge of the photo, as you see it, that the top of the page points to: "top" when the printed lines read from left to right as they are.
After "right", "bottom" or "left" write nothing more: the photo is turned and sent to you again. After "top" or "unsure" go on with the page.`;

const LINE = /^\W*top edge\W+(top|right|bottom|left|unsure)\b[^\n]*/i;

/** How [text] says the photo lies, null when it does not, and the reading without that line. */
export function liesAs(text: string): { lies: Lies | null; reading: string } {
  const line = text.match(LINE);
  if (line === null) return { lies: null, reading: text };
  return {
    lies: line[1]?.toLowerCase() as Lies,
    reading: text.slice(line[0].length).trimStart(),
  };
}

/** The quarter turns counterclockwise that set a photo upright, by the edge its top points to. */
export const QUARTERS = { top: 0, right: 1, bottom: 2, left: 3 } as const;

/** The Exif orientation that shows a photo turned by each count of those quarters (Exif 2.32, tag 274). */
const ORIENTATION = [1, 8, 3, 6] as const;

/** Where the marker segment of [jpeg] at [at] begins, its code and its end; null at the image data. */
function segment(jpeg: Uint8Array, at: number) {
  const code = jpeg[at + 1];
  if (jpeg[at] !== 0xff || code === undefined || code === 0xda) return null;
  const size = ((jpeg[at + 2] ?? 0) << 8) | (jpeg[at + 3] ?? 0);
  return size < 2 ? null : { code, end: at + 2 + size };
}

const EXIF = [0x45, 0x78, 0x69, 0x66, 0, 0];

/**
 * [photo] with the Exif orientation that shows it turned [quarters] counterclockwise; null for a file
 * that is no JPEG or has Exif of its own, whose orientation the provider already applied.
 */
export function turned(
  photo: Uint8Array,
  quarters: number,
): Uint8Array | null {
  if (photo[0] !== 0xff || photo[1] !== 0xd8) return null;
  let at = 2;
  for (let part; (part = segment(photo, at)) !== null; at = part.end) {
    if (
      part.code === 0xe1 && EXIF.every((byte, i) => photo[at + 4 + i] === byte)
    ) return null;
  }
  // deno-fmt-ignore
  const tagged = [
    0xff, 0xe1, 0, 34, ...EXIF,
    // A big-endian TIFF header, its one directory at byte 8 holding one entry: tag 274, one short.
    0x4d, 0x4d, 0, 42, 0, 0, 0, 8,
    0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, ORIENTATION[quarters % 4] ?? 1, 0, 0,
    0, 0, 0, 0,
  ];
  const set = new Uint8Array(photo.length + tagged.length);
  set.set(photo.subarray(0, 2));
  set.set(tagged, 2);
  set.set(photo.subarray(2), 2 + tagged.length);
  return set;
}

/** The data address of the JPEG [photo]. */
export function jpegAddress(photo: Uint8Array): string {
  let binary = "";
  // `String.fromCharCode` takes its bytes as arguments, which a whole photo is too many of.
  for (let at = 0; at < photo.length; at += 0x8000) {
    binary += String.fromCharCode(...photo.subarray(at, at + 0x8000));
  }
  return `data:image/jpeg;base64,${btoa(binary)}`;
}
