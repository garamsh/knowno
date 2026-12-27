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
