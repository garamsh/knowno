import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import type { UserId } from "./auth.ts";
import { photoMark } from "./photo_mark.ts";

const USER = "00000000-0000-4000-8000-00000000000a" as UserId;
const OTHER = "00000000-0000-4000-8000-00000000000b" as UserId;
const PHOTO = new Uint8Array([0xff, 0xd8, 0xff, 1, 2, 3]);

Deno.test("a photo's mark is an HMAC of its user and bytes under a key of its own", async () => {
  const key = createHmac("sha256", "service-key").update("knowno photo mark v1")
    .digest();
  const expected = createHmac("sha256", key).update(`${USER}\0`).update(PHOTO)
    .digest("hex");
  assert.equal((await photoMark("service-key", USER, PHOTO)).toHex(), expected);
});

Deno.test("the same photo of the same user has one mark, and any other photo, user or key another", async () => {
  const mark = (await photoMark("service-key", USER, PHOTO)).toHex();
  assert.equal(
    (await photoMark("service-key", USER, PHOTO.slice())).toHex(),
    mark,
  );
  const changed = PHOTO.slice();
  changed[5] ^= 1;
  for (
    const other of [
      await photoMark("service-key", USER, changed),
      await photoMark("service-key", OTHER, PHOTO),
      await photoMark("another-key", USER, PHOTO),
    ]
  ) assert.notEqual(other.toHex(), mark);
});
