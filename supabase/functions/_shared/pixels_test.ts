// The pictures of supabase/fixtures/picture/, which app/test/media/pixels_only_test.dart reads too,
// so the phone and the functions keep the same bytes.
import assert from "node:assert/strict";
import {
  exifOrientation,
  type ImageType,
  imageTypeOf,
  pixelsOnly,
} from "./pixels.ts";

const folder = new URL("../../fixtures/picture/", import.meta.url);
const picture = (name: string) => Deno.readFileSync(new URL(name, folder));
const text = (bytes: Uint8Array) => new TextDecoder("latin1").decode(bytes);
const { stored } = JSON.parse(text(picture("pictures.json"))) as {
  stored: Record<string, string>;
};

const kept = (bytes: Uint8Array): Uint8Array<ArrayBuffer> => {
  const pixels = pixelsOnly(bytes, imageTypeOf(bytes) as ImageType);
  assert.ok(pixels, "the file is read");
  return pixels;
};

for (const [name, digest] of Object.entries(stored)) {
  Deno.test(`${name} keeps its pixels, its colours and its orientation and loses the rest`, async () => {
    const file = picture(name);
    assert.match(text(file), /Halcyon/, "the setup");

    const pixels = kept(file);

    assert.doesNotMatch(text(pixels), /Halcyon/);
    const sum = new Uint8Array(await crypto.subtle.digest("SHA-256", pixels));
    assert.equal(
      Array.from(sum, (byte) => byte.toString(16).padStart(2, "0")).join(""),
      digest,
    );
    assert.deepEqual(kept(pixels), pixels, "nothing more to leave out");
    const tiff = text(pixels).indexOf("MM\0*");
    assert.equal(
      tiff === -1 ? 1 : exifOrientation(pixels, tiff),
      name.startsWith("turned") ? 6 : 1,
    );
  });
}

const bytesOf = (...parts: (string | ArrayLike<number>)[]) => {
  const all = parts.map((part) =>
    typeof part === "string"
      ? Uint8Array.from(part, (c) => c.charCodeAt(0))
      : Uint8Array.from(part)
  );
  const out = new Uint8Array(all.reduce((sum, part) => sum + part.length, 0));
  let at = 0;
  for (const part of all) {
    out.set(part, at);
    at += part.length;
  }
  return out;
};

/** [kept] and [dropped] in turn, [count] times over. */
const inTurn = (count: number, kept: Uint8Array, dropped: Uint8Array) => {
  const pair = bytesOf(kept, dropped);
  const out = new Uint8Array(count * pair.length);
  for (let i = 0; i < count; i++) out.set(pair, i * pair.length);
  return out;
};

const times = (count: number, part: Uint8Array) =>
  inTurn(count, part, new Uint8Array());

/** A WebP file of [chunks]. */
const webp = (chunks: Uint8Array) => {
  const file = bytesOf("RIFF\0\0\0\0WEBP", chunks);
  new DataView(file.buffer).setUint32(4, file.length - 8, true);
  return file;
};

Deno.test("a file of a great many small parts keeps those listed, in their order", () => {
  const count = 200_000;
  const restart = bytesOf([0xff, 0xdd, 0, 2]);
  const comment = bytesOf([0xff, 0xfe, 0, 2]);
  const [start, end] = [[0xff, 0xd8], [0xff, 0xd9]];
  assert.deepEqual(
    kept(bytesOf(start, inTurn(count, restart, comment), end)),
    bytesOf(start, times(count, restart), end),
  );

  const chunk = (type: string) => bytesOf([0, 0, 0, 0], type, [0, 0, 0, 0]);
  const png = "\x89PNG\r\n\x1a\n";
  assert.deepEqual(
    kept(bytesOf(png, inTurn(count, chunk("IDAT"), chunk("tEXt")))),
    bytesOf(png, times(count, chunk("IDAT"))),
  );

  const part = (type: string) => bytesOf(type, [0, 0, 0, 0]);
  assert.deepEqual(
    kept(webp(inTurn(count, part("ALPH"), part("XMP ")))),
    webp(times(count, part("ALPH"))),
  );

  // Exif with nothing in it, and Exif that ends inside its first entry.
  for (const exif of ["", "MM\0*\0\0\0\x08\0\x01\x01\x12\0\x03\0\0"]) {
    const size = exif.length;
    assert.deepEqual(
      kept(bytesOf(
        start,
        inTurn(
          count,
          restart,
          bytesOf([0xff, 0xe1, 0, 8 + size], "Exif\0\0", exif),
        ),
        end,
      )),
      bytesOf(start, times(count, restart), end),
    );
    const eXIf = bytesOf([0, 0, 0, size], "eXIf", exif, [0, 0, 0, 0]);
    assert.deepEqual(
      kept(bytesOf(png, inTurn(count, chunk("IDAT"), eXIf))),
      bytesOf(png, times(count, chunk("IDAT"))),
    );
    // A WebP names its Exif in the header it opens with.
    const header = bytesOf("VP8X", [10, 0, 0, 0], new Uint8Array(10));
    const EXIF = bytesOf("EXIF", [size, 0, 0, 0], exif);
    assert.deepEqual(
      kept(webp(bytesOf(header, inTurn(count, part("ALPH"), EXIF)))),
      webp(bytesOf(header, times(count, part("ALPH")))),
    );
  }
});

Deno.test("an Exif block cut short names no orientation, its lengths compared before it is read", () => {
  // One entry, the orientation 6.
  const block = bytesOf(
    "MM\0*\0\0\0\x08\0\x01",
    "\x01\x12\0\x03\0\0\0\x01\0\x06\0\0",
  );
  const read = DataView.prototype.getUint16;
  const readLong = DataView.prototype.getUint32;
  let past = 0;
  const counted = (get: typeof read) =>
    function (this: DataView, at: number, little?: boolean) {
      if (at + (get === read ? 2 : 4) > this.byteLength) past++;
      return get.call(this, at, little);
    };
  DataView.prototype.getUint16 = counted(read);
  DataView.prototype.getUint32 = counted(readLong);
  try {
    assert.equal(exifOrientation(block, 0), 6);
    for (let length = 0; length < block.length; length++) {
      assert.equal(exifOrientation(block.subarray(0, length), 0), 1);
    }
  } finally {
    DataView.prototype.getUint16 = read;
    DataView.prototype.getUint32 = readLong;
  }
  assert.equal(past, 0);
});

Deno.test("a file cut off inside a part is refused, where the whole is not", () => {
  for (const name of ["turned.png", "turned.webp", "turned.jpg"]) {
    const file = picture(name);
    assert.ok(kept(file).length > 0, name);
    assert.equal(
      pixelsOnly(file.subarray(0, 40), imageTypeOf(file) as ImageType),
      null,
      name,
    );
  }
});

Deno.test("a WebP frame whose part runs past it is refused, where one that fits is not", () => {
  const part = (type: string, size: number, body: number) =>
    bytesOf(type, [size, 0, 0, 0], new Uint8Array(body));
  const frame = (inside: Uint8Array) =>
    webp(bytesOf("ANMF", [inside.length, 0, 0, 0], inside, part("ALPH", 0, 0)));
  const fields = new Uint8Array(16);
  const whole = frame(bytesOf(fields, part("VP8L", 2, 2)));
  assert.deepEqual(kept(whole), whole);
  for (
    const inside of [
      bytesOf(fields, part("VP8L", 4, 2)),
      bytesOf(fields, "VP8L"),
      new Uint8Array(14),
    ]
  ) {
    assert.equal(pixelsOnly(frame(inside), "image/webp"), null);
  }
});
