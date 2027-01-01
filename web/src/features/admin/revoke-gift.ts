"use server";

import { refresh } from "next/cache";

import { type ActionResult, call, failureMessages, refused } from "./action-call";

/** Takes back what is left of a gift. */
export async function revokeGift(giftId: number): Promise<ActionResult> {
  if (!Number.isSafeInteger(giftId) || giftId < 1) return refused("malformed");
  const result = await call("admin_revoke_gift", { gift_id: giftId });
  if ("failure" in result) return refused(result.failure);
  switch (result.data) {
    case "revoked":
      refresh();
      return { changed: true, message: "거뒀어요." };
    case "none":
      refresh();
      return { changed: false, message: "이미 끝났거나 거둔 선물이에요." };
    case "reauth":
      return { changed: false, message: "보안을 위해 다시 로그인한 뒤 거둬 주세요.", reauth: true };
    default:
      return { changed: false, message: failureMessages.unreadable };
  }
}
