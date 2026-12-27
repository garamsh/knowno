/**
 * A photo that lies on its side set upright (ADR 0303): the reading model says which edge the top of
 * the page points to, and the photo is sent again with the Exif orientation that shows it upright,
 * its pixels untouched.
 */

/** The edge of a photo that the top of its page points to, or that the model could not tell. */
export type Lies = "top" | "right" | "bottom" | "left" | "unsure";

/** Asked at the end of a read's instructions; `liesAs` takes the line it asks for off the reading. */
export const LYING_RULE =
  `Begin with one line saying how the photo lies, which the app takes off: "Top edge: top", "Top edge: right", "Top edge: bottom", "Top edge: left" or "Top edge: unsure". Name the edge of the photo, as you see it, that the top of the page points to: "top" when the printed lines read from left to right as they are.
After "right", "bottom" or "left" write nothing more: the photo is turned and sent to you again. After "top" or "unsure" go on with the page.`;

// `\W` would take Korean letters for marks.
const LINE =
  /^[ \t#*_`"'-]*top edge[ \t:*_`"'-]+(top|right|bottom|left|unsure)\b[^\n]*/im;

/**
 * How [text] says the photo lies, null when it does not, and the reading without that line and what
 * a model may say of it first; what stands before it is the reading where nothing follows.
 */
export function liesAs(text: string): { lies: Lies | null; reading: string } {
  const line = text.match(LINE);
  if (line === null) return { lies: null, reading: text };
  const at = line.index ?? 0;
  const after = text.slice(at + line[0].length).trimStart();
  return {
    lies: line[1]?.toLowerCase() as Lies,
    reading: after === "" ? text.slice(0, at).trimEnd() : after,
  };
}

/** The quarter turns counterclockwise that set a photo upright, by the edge its top points to. */
export const QUARTERS = { top: 0, right: 1, bottom: 2, left: 3 } as const;

/** The Exif orientation that shows a photo turned by each count of those quarters (Exif 2.32, tag 274). */
const ORIENTATION = [1, 8, 3, 6];
const ORIENTATION_TAG = 274;

const EXIF = [0x45, 0x78, 0x69, 0x66, 0, 0];

/** Where [jpeg]'s own Exif segment begins and ends, and the orientation it names, 1 when none. */
function exifOf(
  jpeg: Uint8Array,
): { start: number; end: number; orientation: number } | null {
  const view = new DataView(jpeg.buffer, jpeg.byteOffset, jpeg.byteLength);
  // Marker segments follow one another up to the image data, each two bytes and its own size.
  for (let at = 2; at + 4 <= jpeg.length;) {
    const marker = view.getUint16(at);
    const size = view.getUint16(at + 2);
    if (marker < 0xff01 || marker === 0xffda || size < 2) return null;
    const end = at + 2 + size;
    if (
      marker === 0xffe1 && EXIF.every((byte, i) => jpeg[at + 4 + i] === byte)
    ) {
      const tiff = jpeg.subarray(at + 4 + EXIF.length, end);
      return { start: at, end, orientation: orientationOf(tiff) };
    }
    at = end;
  }
  return null;
}

/** The orientation the first directory of [tiff] names, 1 when it names none or is cut short. */
function orientationOf(tiff: Uint8Array): number {
  const view = new DataView(tiff.buffer, tiff.byteOffset, tiff.byteLength);
  const little = tiff[0] === 0x49;
  try {
    const directory = view.getUint32(4, little);
    const entries = view.getUint16(directory, little);
    for (let i = 0; i < entries; i++) {
      const entry = directory + 2 + 12 * i;
      if (view.getUint16(entry, little) === ORIENTATION_TAG) {
        return view.getUint16(entry + 8, little);
      }
    }
  } catch (error) {
    if (!(error instanceof RangeError)) throw error;
  }
  return 1;
}

/**
 * [photo] with the Exif orientation that shows it turned [quarters] counterclockwise from how it is
 * shown now, in place of any Exif of its own: the app's photos keep the camera's. Null for a file
 * that is no JPEG or whose own orientation mirrors it.
 */
export function turned(
  photo: Uint8Array,
  quarters: number,
): Uint8Array | null {
  if (photo[0] !== 0xff || photo[1] !== 0xd8) return null;
  const own = exifOf(photo) ?? { start: 2, end: 2, orientation: 1 };
  const shown = ORIENTATION.indexOf(own.orientation);
  if (shown === -1) return null;
  const orientation = ORIENTATION[(shown + quarters) % 4] ?? 1;
  // deno-fmt-ignore
  const tagged = [
    0xff, 0xe1, 0, 34, ...EXIF,
    // A big-endian TIFF header, its one directory at byte 8 holding one entry: the tag, one short.
    0x4d, 0x4d, 0, 42, 0, 0, 0, 8,
    0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0,
    0, 0, 0, 0,
  ];
  const { start, end } = own;
  const set = new Uint8Array(photo.length - (end - start) + tagged.length);
  set.set(photo.subarray(0, start));
  set.set(tagged, start);
  set.set(photo.subarray(end), start + tagged.length);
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
