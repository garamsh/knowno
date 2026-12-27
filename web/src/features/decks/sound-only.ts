/**
 * A sound file holding only its sound and what plays it, as the phone's `soundOnly` leaves it:
 * `supabase/fixtures/sound/` holds the two to one result.
 */

/** A box of an MPEG-4 file: its type, and where it, its body and what follows it start. */
type Box = { type: string; start: number; body: number; end: number };

/** Why a file is refused; [soundOnly] answers null for it. */
class Unreadable extends Error {}

/**
 * [encoded], an MPEG-4, MP3 or ADTS AAC file, holding only its sound and what plays it, the
 * compressed sound as it was. An MPEG-4 file keeps its length: every other part of it is blanked
 * in place, so the sound stays where the file says it is. Of the others only the frames are kept.
 * Null for a file cut short, or whose sound cannot be told apart.
 */
export function soundOnly(encoded: Uint8Array): Uint8Array<ArrayBuffer> | null {
  try {
    return textAt(encoded, 4, 4) === "ftyp" ? new Mpeg4(encoded).blanked() : frames(encoded);
  } catch (error) {
    // A DataView refuses a read past its end with a RangeError.
    if (error instanceof Unreadable || error instanceof RangeError) return null;
    throw error;
  }
}

function textAt(bytes: Uint8Array, at: number, length: number): string {
  return String.fromCharCode(...bytes.subarray(at, at + length));
}

/** The type of the empty box that ends a QuickTime list. */
const terminator = "\0\0\0\0";

/**
 * The boxes kept in each box, in the file, `""`, and in a sample description, `"entry"`. Any other
 * is blanked.
 */
const kept = new Map<string, readonly string[]>([
  ["", ["ftyp", "styp", "moov", "moof", "mdat", "sidx"]],
  ["moov", ["mvhd", "trak", "mvex", "iods"]],
  ["trak", ["tkhd", "edts", "mdia"]],
  ["edts", ["elst"]],
  ["mdia", ["mdhd", "hdlr", "elng", "minf"]],
  ["minf", ["smhd", "dinf", "stbl"]],
  [
    "stbl",
    // prettier-ignore
    [
      "stsd", "stts", "ctts", "stsc", "stsz", "stz2", "stco", "co64",
      "stss", "sdtp", "sgpd", "sbgp", "subs", "saiz", "saio",
    ],
  ],
  [
    "entry",
    // prettier-ignore
    [
      "esds", "alac", "dac3", "dec3", "dac4", "dfLa", "dOps", "pcmC",
      "wave", "enda", "chan", "chnl", "srat", "btrt", terminator,
    ],
  ],
  ["wave", ["frma", "mp4a", "esds", "alac", "enda", "chan", terminator]],
  ["mvex", ["mehd", "trex"]],
  ["moof", ["mfhd", "traf"]],
  ["traf", ["tfhd", "tfdt", "trun", "sdtp", "sgpd", "sbgp", "subs", "saiz", "saio"]],
]);

class Mpeg4 {
  readonly #bytes: Uint8Array<ArrayBuffer>;
  readonly #data: DataView;
  /** Where the file holds its sound: each run of samples, start and end. */
  readonly #sound: [number, number][] = [];
  /** The ids of the sound tracks, each with the size of a fragment's sample that states none. */
  readonly #tracks = new Map<number, number>();

  constructor(encoded: Uint8Array) {
    this.#bytes = new Uint8Array(encoded);
    this.#data = new DataView(this.#bytes.buffer);
  }

  blanked(): Uint8Array<ArrayBuffer> {
    const file = this.#boxes(0, this.#bytes.length);
    const movie = only(file, "moov");
    for (const track of this.#in(movie, "trak")) this.#readTrack(track);
    if (this.#tracks.size === 0) throw new Unreadable("no sound track");
    for (const extension of this.#in(movie, "mvex")) {
      for (const box of this.#in(extension, "trex")) {
        const id = this.#data.getUint32(box.body + 4);
        if (this.#tracks.has(id)) this.#tracks.set(id, this.#data.getUint32(box.body + 16));
        else this.#blank(box);
      }
    }
    for (const box of file) if (box.type === "moof") this.#readFragment(box);
    this.#keepEach("", file);
    this.#keepSoundIn(file.filter((box) => box.type === "mdat"));
    return this.#bytes;
  }

  /**
   * The boxes that fill [start] to [end] exactly, or but for the few bytes QuickTime may leave
   * after them where [padded].
   */
  #boxes(start: number, end: number, padded = false): Box[] {
    const boxes: Box[] = [];
    for (let at = start; at < end;) {
      if (padded && end - at < 8) break;
      let body = at + 8;
      let size = this.#data.getUint32(at);
      if (size === 1) {
        body += 8;
        size = this.#wide(at + 8);
      } else if (size === 0) {
        size = end - at;
      }
      if (at + size < body || at + size > end)
        throw new Unreadable("a box passes the end of what holds it");
      boxes.push({ type: textAt(this.#bytes, at + 4, 4), start: at, body, end: at + size });
      at += size;
    }
    return boxes;
  }

  /** The 64-bit number at [at]. */
  #wide(at: number): number {
    return this.#data.getUint32(at) * 0x100000000 + this.#data.getUint32(at + 4);
  }

  #in(box: Box, type: string): Box[] {
    return this.#boxes(box.body, box.end).filter((inner) => inner.type === type);
  }

  #blank(box: Box): void {
    this.#bytes.set([0x66, 0x72, 0x65, 0x65], box.start + 4); // free
    this.#clear(box.body, box.end);
  }

  #clear(from: number, to: number): void {
    if (from > to || to > this.#bytes.length)
      throw new Unreadable("a part is shorter than it says");
    this.#bytes.fill(0, from, to);
  }

  /**
   * Blanks what the boxes of [parent], from [start] to [end], hold beside the sound, and what
   * follows them.
   */
  #keepIn(parent: string, start: number, end: number): void {
    const boxes = this.#boxes(start, end, true);
    this.#keepEach(parent, boxes);
    this.#clear(boxes.at(-1)?.end ?? start, end);
  }

  /** Blanks what [boxes] of [parent] hold beside the sound. */
  #keepEach(parent: string, boxes: readonly Box[]): void {
    for (const box of boxes) {
      if (!kept.get(parent)?.includes(box.type)) {
        this.#blank(box);
      } else if (kept.has(box.type)) {
        this.#keepIn(box.type, box.body, box.end);
      } else if (["mvhd", "tkhd", "mdhd"].includes(box.type)) {
        // When it was made and changed, in 8 bytes each from version 1.
        const times = this.#data.getUint8(box.body) === 0 ? 8 : 16;
        this.#clear(box.body + 4, box.body + 4 + times);
      } else if (box.type === "hdlr") {
        // The name after the track's type.
        this.#clear(box.body + 24, box.end);
      } else if (box.type === "dinf") {
        this.#keepReferences(box);
      } else if (box.type === "stsd") {
        this.#keepDescriptions(box);
      } else if (box.type === terminator) {
        this.#clear(box.body, box.end);
      }
    }
  }

  /**
   * Blanks what the references of [information] name: the sound is in the file itself, which their
   * flags state.
   */
  #keepReferences(information: Box): void {
    const references = only(this.#boxes(information.body, information.end), "dref");
    for (const box of this.#boxes(references.body + 8, references.end))
      this.#clear(box.body + 4, box.end);
  }

  /** Blanks what the sample descriptions of [table] hold beside what decodes the sound. */
  #keepDescriptions(table: Box): void {
    const data = this.#data;
    for (const entry of this.#boxes(table.body + 8, table.end, true)) {
      // Only a table of version 0 holds QuickTime's longer entries.
      const version = data.getUint8(table.body) === 0 ? data.getUint16(entry.body + 8) : 0;
      const head = [28, 44, 64][version];
      if (head === undefined) throw new Unreadable("an entry of an unknown version");
      const start = entry.body + head;
      if (this.#boxes(start, entry.end, true).some((box) => box.type === "sinf"))
        throw new Unreadable("an encrypted sound");
      this.#keepIn("entry", start, entry.end);
    }
  }

  /** Blanks what [media] hold outside the sound. */
  #keepSoundIn(media: readonly Box[]): void {
    const sound = this.#sound.sort(([a], [b]) => a - b);
    let next = 0;
    for (const box of media) {
      let blankFrom = box.body;
      for (let run = sound[next]; run && run[0] < box.end; run = sound[next]) {
        const [start, end] = run;
        if (start < box.body || end > box.end)
          throw new Unreadable("the sound is not where the file says");
        if (start > blankFrom) this.#clear(blankFrom, start);
        blankFrom = Math.max(blankFrom, end);
        next += 1;
      }
      this.#clear(blankFrom, box.end);
    }
    if (next < sound.length) throw new Unreadable("the sound is not where the file says");
  }

  #addSound(start: number, size: number): void {
    if (size > 0) this.#sound.push([start, start + size]);
  }

  /**
   * Notes where the sound of [track] is, or blanks a track of another kind, such as the names of
   * a file's chapters.
   */
  #readTrack(track: Box): void {
    const data = this.#data;
    const media = only(this.#in(track, "mdia"), "mdia");
    const handler = only(this.#in(media, "hdlr"), "hdlr");
    if (textAt(this.#bytes, handler.body + 8, 4) !== "soun") {
      this.#blank(track);
      return;
    }
    const header = only(this.#in(track, "tkhd"), "tkhd").body;
    this.#tracks.set(data.getUint32(header + (data.getUint8(header) === 0 ? 12 : 20)), 0);
    const table = only(this.#in(only(this.#in(media, "minf"), "minf"), "stbl"), "stbl");
    const boxes = this.#boxes(table.body, table.end);
    const sizeOf = this.#sampleSizes(boxes);
    const runs = only(boxes, "stsc").body;
    const runCount = data.getUint32(runs + 4);
    const wide = boxes.some((box) => box.type === "co64");
    const chunks = only(boxes, wide ? "co64" : "stco").body;
    const chunkCount = data.getUint32(chunks + 4);
    let sample = 0;
    let run = 0;
    for (let chunk = 0; chunk < chunkCount; chunk += 1) {
      // A run of chunks holds until the first chunk, from 1, of the next.
      while (run + 1 < runCount && data.getUint32(runs + 8 + (run + 1) * 12) <= chunk + 1) run += 1;
      const samples = data.getUint32(runs + 8 + run * 12 + 4);
      const size = sizeOf(sample, samples);
      sample += samples;
      this.#addSound(
        wide ? this.#wide(chunks + 8 + chunk * 8) : data.getUint32(chunks + 8 + chunk * 4),
        size,
      );
    }
  }

  /** The size of a number of samples from the first of them, by a sample table's [boxes]. */
  #sampleSizes(boxes: readonly Box[]): (first: number, samples: number) => number {
    const data = this.#data;
    const compact = boxes.some((box) => box.type === "stz2");
    const { body } = only(boxes, compact ? "stz2" : "stsz");
    const count = data.getUint32(body + 8);
    const sizes = body + 12;
    const same = compact ? 0 : data.getUint32(body + 4);
    const bits = compact ? data.getUint8(body + 7) : 32;
    if (![4, 8, 16, 32].includes(bits)) throw new Unreadable("samples of an unknown size");
    const sizeAt = (i: number): number => {
      if (bits === 4) return (data.getUint8(sizes + (i >> 1)) >> (i % 2 === 0 ? 4 : 0)) & 0xf;
      if (bits === 8) return data.getUint8(sizes + i);
      return bits === 16 ? data.getUint16(sizes + i * 2) : data.getUint32(sizes + i * 4);
    };
    return (first, samples) => {
      if (first + samples > count) throw new Unreadable("a chunk holds a sample of no size");
      if (same !== 0) return samples * same;
      let size = 0;
      for (let i = first; i < first + samples; i += 1) size += sizeAt(i);
      return size;
    };
  }

  /** Notes where the sound of [fragment] is, and blanks its other tracks. */
  #readFragment(fragment: Box): void {
    const data = this.#data;
    // Where a track's samples start when it does not say.
    let follows = fragment.start;
    for (const track of this.#in(fragment, "traf")) {
      const header = only(this.#in(track, "tfhd"), "tfhd").body;
      const flags = data.getUint32(header) & 0xffffff;
      const id = data.getUint32(header + 4);
      let at = header + 8;
      let base = flags & 0x20000 ? fragment.start : follows;
      if (flags & 0x1) {
        base = this.#wide(at);
        at += 8;
      }
      if (flags & 0x2) at += 4;
      if (flags & 0x8) at += 4;
      const sameSize = flags & 0x10 ? data.getUint32(at) : (this.#tracks.get(id) ?? 0);
      let start = base;
      for (const run of this.#in(track, "trun")) {
        const runFlags = data.getUint32(run.body) & 0xffffff;
        const samples = data.getUint32(run.body + 4);
        let entry = run.body + 8;
        if (runFlags & 0x1) {
          start = base + data.getInt32(entry);
          entry += 4;
        }
        if (runFlags & 0x4) entry += 4;
        let size = samples * sameSize;
        if (runFlags & 0x200) {
          // Each sample states its length, its size, its flags and its shift, where the run has them.
          size = 0;
          if (runFlags & 0x100) entry += 4;
          const stride = [0x100, 0x200, 0x400, 0x800].filter((flag) => runFlags & flag).length * 4;
          for (let i = 0; i < samples; i += 1) size += data.getUint32(entry + i * stride);
        }
        if (this.#tracks.has(id)) this.#addSound(start, size);
        start += size;
      }
      follows = start;
      if (!this.#tracks.has(id)) this.#blank(track);
    }
  }
}

function only(boxes: readonly Box[], type: string): Box {
  const [box, another] = boxes.filter((candidate) => candidate.type === type);
  if (!box || another) throw new Unreadable(`not one ${type} box`);
  return box;
}

/**
 * The MP3 or ADTS AAC frames of [bytes], one after another. A frame cut short at the end, a
 * fraction of a second, is left out.
 */
function frames(bytes: Uint8Array): Uint8Array<ArrayBuffer> {
  const found: Uint8Array[] = [];
  let stream: number | undefined;
  let following = false;
  for (let at = 0; at < bytes.length;) {
    const tag = tagSize(bytes, at);
    if (tag !== null) {
      at += tag;
      following = false;
      continue;
    }
    const frame = frameAt(bytes, at);
    const end = at + (frame?.size ?? 0);
    // Bytes that only look like a frame are not followed by another.
    if (
      frame &&
      frame.stream === (stream ?? frame.stream) &&
      end <= bytes.length &&
      (following ||
        end === bytes.length ||
        tagSize(bytes, end) !== null ||
        frameAt(bytes, end)?.stream === frame.stream)
    ) {
      found.push(bytes.subarray(at, end));
      stream = frame.stream;
      following = true;
      at = end;
    } else {
      following = false;
      at += 1;
    }
  }
  if (found.length === 0) throw new Unreadable("no sound frame");
  const out = new Uint8Array(found.reduce((size, frame) => size + frame.length, 0));
  let at = 0;
  for (const frame of found) {
    out.set(frame, at);
    at += frame.length;
  }
  return out;
}

/** The size of the ID3v2 tag at [at], with its header; null where none is. */
function tagSize(bytes: Uint8Array, at: number): number | null {
  if (at + 10 > bytes.length || bytes[at] !== 0x49 || textAt(bytes, at, 3) !== "ID3") return null;
  const [flags = 0, ...sizes] = bytes.subarray(at + 5, at + 10);
  // A footer repeats the header.
  return sizes.reduce((size, byte) => (size << 7) | (byte & 0x7f), 0) + (flags & 0x10 ? 20 : 10);
}

/**
 * The bit rates of MP3 frames, in kbit/s, by what the header states from 1: layers I, II and III
 * of MPEG-1, then layer I and the others of MPEG-2.
 */
const bitRates = [
  [32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448],
  [32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
  [32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
  [32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256],
  [8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
] as const;

/**
 * The size of the MP3 or ADTS AAC frame whose header is at [at], and what every frame of its
 * stream shares; null where no frame's header is.
 */
function frameAt(bytes: Uint8Array, at: number): { size: number; stream: number } | null {
  if (at + 7 > bytes.length || bytes[at] !== 0xff) return null;
  const [, second = 0, third = 0, fourth = 0, fifth = 0, sixth = 0] = bytes.subarray(at, at + 7);
  // All but whether a checksum follows the header.
  const kind = second & 0xfe;
  if ((kind & 0xf6) === 0xf0) {
    const size = ((fourth & 0x3) << 11) | (fifth << 3) | (sixth >> 5);
    if (size <= 7 || ((third >> 2) & 0xf) > 12) return null;
    return { size, stream: (kind << 8) | (third & 0xfc) };
  }
  const version = (second >> 3) & 0x3;
  const layer = 4 - ((second >> 1) & 0x3);
  const first = version === 3;
  const rate = bitRates[first ? layer - 1 : layer === 1 ? 3 : 4]?.[(third >> 4) - 1];
  const sampling = [44_100, 48_000, 32_000][(third >> 2) & 0x3];
  if ((second & 0xe0) !== 0xe0 || version === 1 || layer === 4 || !rate || !sampling) return null;
  const hertz = Math.floor(sampling / (first ? 1 : version === 2 ? 2 : 4));
  const padding = (third >> 1) & 0x1;
  const size =
    layer === 1
      ? (Math.floor((12_000 * rate) / hertz) + padding) * 4
      : Math.floor(((layer === 3 && !first ? 72_000 : 144_000) * rate) / hertz) + padding;
  return { size, stream: (kind << 8) | (third & 0x0c) };
}
