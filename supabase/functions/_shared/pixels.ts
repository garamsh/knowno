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

/** The orientation the Exif block at [at] names, 1 when it names none. */
export function exifOrientation(bytes: Uint8Array, at: number): number {
  const little = opens(bytes, at, "II");
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  try {
    const entries = at + view.getUint32(at + 4, little);
    const count = view.getUint16(entries, little);
    for (let index = 0; index < count; index++) {
      const entry = entries + 2 + index * 12;
      if (view.getUint16(entry, little) === 0x0112) {
        return view.getUint16(entry + 8, little);
      }
    }
  } catch (error) {
    if (!(error instanceof RangeError)) throw error;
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
  const parts = type === "image/jpeg"
    ? jpegParts(bytes)
    : type === "image/png"
    ? pngParts(bytes)
    : webpParts(bytes);
  return parts && joined(parts);
}

type Part = Uint8Array | readonly number[];

function joined(parts: readonly Part[]): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(
    parts.reduce((size, part) => size + part.length, 0),
  );
  let at = 0;
  for (const part of parts) {
    out.set(part, at);
    at += part.length;
  }
  return out;
}

const ascii = (text: string) => Array.from(text, (c) => c.charCodeAt(0));

function jpegParts(bytes: Uint8Array): Part[] | null {
  const parts: Part[] = [[0xff, 0xd8]];
  for (let at = 2; at < bytes.length;) {
    if (bytes[at] !== 0xff) return null;
    const marker = bytes[at + 1];
    if (marker === 0xff) {
      at += 1;
      continue;
    }
    // The end of the image: what a camera appends after it is not drawn.
    if (marker === 0xd9) break;
    if (at + 4 > bytes.length) return null;
    let end = at + 2 + ((bytes[at + 2] << 8) | bytes[at + 3]);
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
    if (!(end <= bytes.length)) return null;
    const body = at + 4;
    const kept = marker === 0xe0
      ? opens(bytes, body, "JFIF\0")
      : marker === 0xe2
      ? opens(bytes, body, "ICC_PROFILE\0")
      // The colour transform of the pixels.
      : marker === 0xee
      ? opens(bytes, body, "Adobe")
      : marker !== 0xfe && (marker < 0xe0 || marker > 0xef);
    if (kept) {
      parts.push(bytes.subarray(at, end));
    } else if (marker === 0xe1 && opens(bytes, body, EXIF)) {
      const orientation = orientationAlone(
        bytes.subarray(0, end),
        body + EXIF.length,
      );
      if (orientation) {
        const size = 2 + EXIF.length + orientation.length;
        parts.push([0xff, 0xe1, 0, size], ascii(EXIF), orientation);
      }
    }
    at = end;
  }
  parts.push([0xff, 0xd9]);
  return parts;
}

/** The PNG chunks that hold pixels, their colours or their frames. */
// deno-fmt-ignore
const PNG_CHUNKS = new Set([
  "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "bKGD", "sBIT", "pHYs",
  "iCCP", "sRGB", "gAMA", "cHRM", "cICP", "mDCV", "cLLI",
  "acTL", "fcTL", "fdAT",
]);

function pngParts(bytes: Uint8Array): Part[] | null {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const parts: Part[] = [bytes.subarray(0, 8)];
  for (let at = 8; at < bytes.length;) {
    if (at + 12 > bytes.length) return null;
    const end = at + 12 + view.getUint32(at);
    if (end > bytes.length) return null;
    const type = String.fromCharCode(...bytes.subarray(at + 4, at + 8));
    if (PNG_CHUNKS.has(type)) {
      parts.push(bytes.subarray(at, end));
    } else if (type === "eXIf") {
      const orientation = orientationAlone(bytes.subarray(0, end - 4), at + 8);
      if (orientation) {
        const chunk = [...ascii(type), ...orientation];
        const size = [0, 0, 0, orientation.length];
        parts.push(
          size,
          chunk,
          [24, 16, 8, 0].map((by) => (crc32(chunk) >>> by) & 0xff),
        );
      }
    }
    if (type === "IEND") break;
    at = end;
  }
  return parts;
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
const WEBP_CHUNKS = new Set(["VP8 ", "VP8L", "ALPH", "ANIM", "ANMF", "ICCP"]);

function webpParts(bytes: Uint8Array): Part[] | null {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const parts: Part[] = [];
  let extended: Uint8Array | null = null;
  const fileEnd = 8 + view.getUint32(4, true);
  for (let at = 12; at < fileEnd;) {
    if (at + 8 > bytes.length) return null;
    const size = view.getUint32(at + 4, true);
    // A chunk of an odd size is followed by one byte of padding.
    const end = at + 8 + size + size % 2;
    if (end > bytes.length) return null;
    const type = String.fromCharCode(...bytes.subarray(at, at + 4));
    if (type === "VP8X") {
      extended = bytes.slice(at, end);
      // No Exif, 0x08, and no XMP, 0x04.
      extended[8] &= ~0x0c;
      parts.push(extended);
    } else if (WEBP_CHUNKS.has(type)) {
      parts.push(bytes.subarray(at, end));
    } else if (type === "EXIF" && extended) {
      // Some writers open the chunk as a JPEG's segment opens.
      const body = at + 8 + (opens(bytes, at + 8, EXIF) ? EXIF.length : 0);
      const orientation = orientationAlone(
        bytes.subarray(0, at + 8 + size),
        body,
      );
      if (orientation) {
        extended[8] |= 0x08;
        parts.push(ascii(type), [orientation.length, 0, 0, 0], orientation);
      }
    }
    at = end;
  }
  const size = 4 + parts.reduce((sum, part) => sum + part.length, 0);
  const header = new Uint8Array(ascii("RIFF\0\0\0\0WEBP"));
  new DataView(header.buffer).setUint32(4, size, true);
  return [header, ...parts];
}
