"use server";

import { refresh } from "next/cache";

import { call, failureMessages, parseUserId } from "./action-call";
import { giftLimits, giftUnanswered } from "./gift-terms";

/**
 * What the gift form shows after an attempt. An `unsettled` one got no answer about the gift, so it
 * is sent again under the same number, which the server gives once; after any other answer the
 * next attempt is a new request. `reauth` asks the admin to sign in again.
 */
export type GiveGiftState = {
  message: string;
  outcome: "given" | "reauth" | "refused" | "unsettled";
};

/** The sentence each of the server's answers reads as. */
const answers: Record<string, string> = {
  given: "지급했어요.",
  reauth: "보안을 위해 다시 로그인한 뒤 지급해 주세요.",
  no_user: "없는 사용자예요.",
  bad_gift: "날 수는 1에서 31, 사진은 1에서 200, 이유는 500자까지예요.",
  not_eligible: "관리자, 스페셜, 프로 계정에는 지급하지 않아요.",
  paid: "결제한 플러스에는 날을 줄 수 없어요. 사진을 지급해 주세요.",
  has_plan: "관리자가 지정한 요금제가 있어 날을 줄 수 없어요. 사진을 지급해 주세요.",
  request_reused: "앞서 보낸 지급과 내용이 달라요. 지급한 것을 확인하고 다시 눌러 주세요.",
};

/** Gives the form's `user` its `amount` of Plus days or photos, once for its `request_id`. */
export async function giveGift(form: FormData): Promise<GiveGiftState> {
  const userId = parseUserId(form.get("user"));
  const requestId = parseUserId(form.get("request_id"));
  const kind = form.get("kind");
  const amount = Number(form.get("amount"));
  const reason = form.get("reason");
  const refusedHere = (message: string): GiveGiftState => ({ message, outcome: "unsettled" });
  if (userId === null || requestId === null || (kind !== "plus" && kind !== "photos")) {
    return refusedHere(failureMessages.malformed);
  }
  if (
    typeof reason !== "string" ||
    reason.trim() === "" ||
    reason.length > 500 ||
    !Number.isInteger(amount) ||
    amount < 1 ||
    amount > giftLimits[kind]
  ) {
    return refusedHere(answers.bad_gift ?? failureMessages.malformed);
  }
  const result = await call("admin_give_gift", {
    user_id: userId,
    kind,
    amount,
    reason,
    request_id: requestId,
    next_month: form.get("next_month") === "true",
  });
  if ("failure" in result) {
    // A refusal of the caller gave nothing; any other failure may have given.
    if (result.failure === "rejected") {
      return { message: failureMessages.rejected, outcome: "refused" };
    }
    return { message: giftUnanswered, outcome: "unsettled" };
  }
  const answer = typeof result.data === "string" ? answers[result.data] : undefined;
  if (answer === undefined) return refusedHere(giftUnanswered);
  if (result.data === "given") refresh();
  const outcome = result.data === "given" || result.data === "reauth" ? result.data : "refused";
  return { message: answer, outcome };
}
