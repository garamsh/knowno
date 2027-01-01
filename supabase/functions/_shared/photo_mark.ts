/** The value that tells whether a photo sent again is one its user sent before (ADR 0315). */

import type { UserId } from "./auth.ts";

const PURPOSE = "knowno photo mark v1";

/**
 * The 32-byte mark of [photo] sent by [userId]: an HMAC of both, under a key made from
 * [serviceRoleKey] for this alone. One photo has another mark for each user, and none can be made
 * or checked without the key.
 */
export async function photoMark(
  serviceRoleKey: string,
  userId: UserId,
  photo: Uint8Array<ArrayBuffer>,
): Promise<Uint8Array> {
  const text = new TextEncoder();
  const key = await hmac(text.encode(serviceRoleKey), text.encode(PURPOSE));
  const owner = text.encode(`${userId}\0`);
  const message = new Uint8Array(owner.length + photo.length);
  message.set(owner);
  message.set(photo, owner.length);
  return await hmac(key, message);
}

async function hmac(
  key: Uint8Array<ArrayBuffer>,
  message: Uint8Array<ArrayBuffer>,
): Promise<Uint8Array<ArrayBuffer>> {
  const imported = await crypto.subtle.importKey(
    "raw",
    key,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return new Uint8Array(await crypto.subtle.sign("HMAC", imported, message));
}
