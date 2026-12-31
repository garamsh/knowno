/**
 * An image file holding only its pixels, how they are drawn and which way up (ADR 0298), as the
 * phone's `pixelsOnly` leaves it. `supabase/fixtures/picture/` holds the two to one result.
 */

export const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp"] as const;
export type ImageType = (typeof IMAGE_TYPES)[number];

/** Whether [bytes] holds [text] at [at]. */
export function opens(bytes: Uint8Array, at: number, text: string): boolean {
  for (let i = 0; i < text.length; i++) {
    if (bytes[at + i] !== text.charCodeAt(i)) return false;
  }
  return true;
}

/** The type [bytes] open with, null for any other; a declared type is not trusted. */
export function imageTypeOf(bytes: Uint8Array): ImageType | null {
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return "image/jpeg";
  }
  if (bytes[0] === 0x89 && opens(bytes, 1, "PNG\r\n\x1a\n")) return "image/png";
  return opens(bytes, 0, "RIFF") && opens(bytes, 8, "WEBP")
    ? "image/webp"
    : null;
}

/**
 * The orientation the Exif block at [at] names, 1 when it names none or ends before it. Its lengths
 * are compared before it is read.
 */
export function exifOrientation(bytes: Uint8Array, at: number): number {
  if (at + 8 > bytes.length) return 1;
  const little = opens(bytes, at, "II");
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const entries = at + view.getUint32(at + 4, little);
  if (entries + 2 > bytes.length) return 1;
  const count = view.getUint16(entries, little);
  for (let index = 0; index < count; index++) {
    const entry = entries + 2 + index * 12;
    if (entry + 12 > bytes.length) return 1;
    if (view.getUint16(entry, little) === 0x0112) {
      return view.getUint16(entry + 8, little);
    }
  }
  return 1;
}

const EXIF = "Exif\0\0";

/** A TIFF block naming only the orientation the one at [at] names; null where that is upright. */
function orientationAlone(bytes: Uint8Array, at: number): number[] | null {
  const orientation = exifOrientation(bytes, at);
  if (orientation < 2 || orientation > 8) return null;
  // A big-endian header, its one directory at byte 8 holding one entry: the tag, one short.
  // deno-fmt-ignore
  return [
    0x4d, 0x4d, 0, 42, 0, 0, 0, 8,
    0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0,
    0, 0, 0, 0,
  ];
}

/**
 * [bytes], an image of [type], holding only its pixels, how they are drawn and which way up: every
 * part of the file not known to be one of those is left out, and the compressed pixels are copied
 * as they are. Null for a file whose parts cannot be told apart.
 */
export function pixelsOnly(
  bytes: Uint8Array,
  type: ImageType,
): Uint8Array<ArrayBuffer> | null {
  const kept = new Kept(bytes);
  const read = type === "image/jpeg"
    ? keepJpeg(bytes, kept)
    : type === "image/png"
    ? keepPng(bytes, kept)
    : keepWebp(bytes, kept);
  return read ? kept.bytes : null;
}

/** What is kept of a file, written into one buffer as it is read. */
class Kept {
  readonly #out: Uint8Array<ArrayBuffer>;
  /** How many bytes are kept so far. */
  length = 0;

  /** For [source]: at most its bytes, one orientation block, an end marker and a padding byte. */
  constructor(source: Uint8Array) {
    this.#out = new Uint8Array(source.length + 64);
  }

  add(part: ArrayLike<number>): void {
    this.#out.set(part, this.length);
    this.length += part.length;
  }

  /** What is kept, itself and not a copy, so a byte of it can still be changed. */
  get bytes(): Uint8Array<ArrayBuffer> {
    return this.#out.subarray(0, this.length);
  }
}

const ascii = (text: string) => Array.from(text, (c) => c.charCodeAt(0));

/**
 * The JPEG segments that hold pixels: the frames, 0xc0 to 0xcf but for the reserved 0xc8, among
 * them the Huffman (0xc4) and arithmetic (0xcc) tables, then the scan, the quantization tables, the
 * line count, the restart interval, and a hierarchical file's two.
 */
const isJpegPixels = (marker: number) =>
  marker >= 0xc0 && marker <= 0xcf && marker !== 0xc8 ||
  marker >= 0xda && marker <= 0xdf;

/** A JFIF segment's length without the small preview that may follow its fields. */
const JFIF_SIZE = 16;

function keepJpeg(bytes: Uint8Array, kept: Kept): boolean {
  let oriented = false;
  kept.add([0xff, 0xd8]);
  for (let at = 2; at < bytes.length;) {
    if (bytes[at] !== 0xff) return false;
    const marker = bytes[at + 1];
    if (marker === 0xff) {
      at += 1;
      continue;
    }
    // The end of the image: what a camera appends after it is not drawn.
    if (marker === 0xd9) break;
    // A marker that stands alone, with no length after it.
    if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd8)) {
      at += 2;
      continue;
    }
    if (at + 4 > bytes.length) return false;
    const size = (bytes[at + 2] << 8) | bytes[at + 3];
    let end = at + 2 + size;
    // A scan's compressed pixels follow its header, up to the next marker that is neither a stuffed
    // byte nor a restart.
    if (marker === 0xda) {
      for (
        end = bytes.indexOf(0xff, end);
        end !== -1;
        end = bytes.indexOf(0xff, end + 1)
      ) {
        const next = bytes[end + 1];
        if (next && next !== 0xff && (next < 0xd0 || next > 0xd7)) break;
      }
      if (end === -1) end = bytes.length;
    }
    if (!(end <= bytes.length)) return false;
    const body = at + 4;
    if (
      isJpegPixels(marker) ||
      (marker === 0xe2 && opens(bytes, body, "ICC_PROFILE\0")) ||
      // The colour transform of the pixels.
      (marker === 0xee && opens(bytes, body, "Adobe"))
    ) {
      kept.add(bytes.subarray(at, end));
    } else if (
      marker === 0xe0 && size >= JFIF_SIZE && opens(bytes, body, "JFIF\0")
    ) {
      kept.add([0xff, 0xe0, 0, JFIF_SIZE]);
      kept.add(bytes.subarray(body, at + JFIF_SIZE));
      // The width and the height of the preview.
      kept.add([0, 0]);
    } else if (marker === 0xe1 && !oriented && opens(bytes, body, EXIF)) {
      const orientation = orientationAlone(
        bytes.subarray(0, end),
        body + EXIF.length,
      );
      if (orientation) {
        oriented = true;
        kept.add([0xff, 0xe1, 0, 2 + EXIF.length + orientation.length]);
        kept.add(ascii(EXIF));
        kept.add(orientation);
      }
    }
    at = end;
  }
  kept.add([0xff, 0xd9]);
  return true;
}

/** The PNG chunks that hold pixels, their colours or their frames. */
// deno-fmt-ignore
const PNG_CHUNKS = new Set([
  "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "bKGD", "sBIT", "pHYs",
  "iCCP", "sRGB", "gAMA", "cHRM", "cICP", "mDCV", "cLLI",
  "acTL", "fcTL", "fdAT",
]);

function keepPng(bytes: Uint8Array, kept: Kept): boolean {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let oriented = false;
  kept.add(bytes.subarray(0, 8));
  for (let at = 8; at < bytes.length;) {
    if (at + 12 > bytes.length) return false;
    const end = at + 12 + view.getUint32(at);
    if (end > bytes.length) return false;
    const type = String.fromCharCode(...bytes.subarray(at + 4, at + 8));
    if (PNG_CHUNKS.has(type)) {
      kept.add(bytes.subarray(at, end));
    } else if (type === "eXIf" && !oriented) {
      const orientation = orientationAlone(bytes.subarray(0, end - 4), at + 8);
      if (orientation) {
        oriented = true;
        const chunk = [...ascii(type), ...orientation];
        kept.add([0, 0, 0, orientation.length]);
        kept.add(chunk);
        kept.add([24, 16, 8, 0].map((by) => (crc32(chunk) >>> by) & 0xff));
      }
    }
    if (type === "IEND") break;
    at = end;
  }
  return true;
}

/** A PNG chunk's checksum of its type and data (PNG 3, annex D). */
function crc32(bytes: readonly number[]): number {
  let crc = -1;
  for (const byte of bytes) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit++) {
      crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
    }
  }
  return ~crc;
}

/** The WebP chunks that hold pixels, their colours or their frames. */
const WEBP_CHUNKS = new Set(["VP8 ", "VP8L", "ALPH", "ANIM", "ICCP"]);

/** Those a frame of an animation holds after its own fields. */
const WEBP_FRAME_CHUNKS = new Set(["VP8 ", "VP8L", "ALPH"]);
const WEBP_FRAME_FIELDS = 16;

/** Keeps the frame that is the chunk from [at] to [end]: its fields and its pixels. */
function keepWebpFrame(
  bytes: Uint8Array,
  view: DataView,
  at: number,
  end: number,
  kept: Kept,
): boolean {
  const body = at + 8 + WEBP_FRAME_FIELDS;
  if (body > end) return false;
  const start = kept.length;
  // Its size, at byte 4, is written once it is known.
  kept.add(bytes.subarray(at, body));
  for (let part = body; part < end;) {
    if (part + 8 > end) return false;
    const size = view.getUint32(part + 4, true);
    const partEnd = part + 8 + size;
    if (partEnd > end) return false;
    const type = String.fromCharCode(...bytes.subarray(part, part + 4));
    if (WEBP_FRAME_CHUNKS.has(type)) {
      kept.add(bytes.subarray(part, partEnd));
      if (size % 2 === 1) kept.add([0]);
    }
    part = partEnd + size % 2;
  }
  const size = kept.length - start - 8;
  kept.bytes.set([size, size >>> 8, size >>> 16, size >>> 24], start + 4);
  return true;
}

function keepWebp(bytes: Uint8Array, kept: Kept): boolean {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  // Where the byte that says what the file holds is kept, once there is one.
  let flags: number | null = null;
  let oriented = false;
  // Its size, at byte 4, is written once it is known.
  kept.add(ascii("RIFF\0\0\0\0WEBP"));
  const fileEnd = 8 + view.getUint32(4, true);
  for (let at = 12; at < fileEnd;) {
    if (at + 8 > bytes.length) return false;
    const size = view.getUint32(at + 4, true);
    const end = at + 8 + size;
    if (end > bytes.length) return false;
    const type = String.fromCharCode(...bytes.subarray(at, at + 4));
    if (type === "ANMF") {
      if (!keepWebpFrame(bytes, view, at, end, kept)) return false;
    } else if (type === "VP8X" || WEBP_CHUNKS.has(type)) {
      const start = kept.length;
      kept.add(bytes.subarray(at, end));
      // A chunk of an odd size is followed by one byte of padding.
      if (size % 2 === 1) kept.add([0]);
      if (type === "VP8X" && size > 0) {
        flags = start + 8;
        // No Exif, 0x08, and no XMP, 0x04.
        kept.bytes[flags] &= ~0x0c;
      }
    } else if (type === "EXIF" && flags !== null && !oriented) {
      // Some writers open the chunk as a JPEG's segment opens.
      const body = at + 8 + (opens(bytes, at + 8, EXIF) ? EXIF.length : 0);
      const orientation = orientationAlone(bytes.subarray(0, end), body);
      if (orientation) {
        oriented = true;
        kept.bytes[flags] |= 0x08;
        kept.add(ascii(type));
        kept.add([orientation.length, 0, 0, 0]);
        kept.add(orientation);
      }
    }
    // Some writers leave out the padding of the last chunk.
    at = end + size % 2;
  }
  const file = kept.bytes;
  new DataView(file.buffer).setUint32(4, file.length - 8, true);
  return true;
}

/**
 * An image whose decoded size and type have been checked, holding its pixels, their colours and its
 * orientation alone (ADR 0298); `base64` is never logged or stored.
 */
export type Image = { readonly type: ImageType; readonly base64: string };

/** The image [base64] holds, null for one that is not a whole JPEG, PNG or WebP file. */
export function readImage(base64: string): Image | null {
  const binary = atob(base64);
  const file = new Uint8Array(binary.length);
  for (let at = 0; at < file.length; at++) file[at] = binary.charCodeAt(at);
  const type = imageTypeOf(file);
  const bytes = type && pixelsOnly(file, type);
  if (!bytes) return null;
  let pixels = "";
  // `String.fromCharCode` takes its bytes as arguments, which a whole photo is too many of.
  for (let at = 0; at < bytes.length; at += 0x8000) {
    pixels += String.fromCharCode(...bytes.subarray(at, at + 0x8000));
  }
  return { type, base64: btoa(pixels) };
}
