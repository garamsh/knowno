"use server";

import { refresh } from "next/cache";

import { studyDayEnd, studyDayStart } from "@/features/study";
import { field } from "@/supabase/row";

import { call, failureMessages, parseUserId } from "./action-call";
import { adminTimeZone } from "./read-admin";

/** What a user's plan form shows after an attempt. */
export type GrantPlanState = { message: string | null };

/** What the form says once it granted each plan. */
const granted = {
  pro: "플러스로 지정했어요.",
  max: "프로로 지정했어요.",
  special: "스페셜로 지정했어요.",
} as const;

/**
 * Puts the form's `user` on its `plan`, Pro, Max or 스페셜, Max and 스페셜 until the end of the
 * study day of `ends_on` in the admin's zone, or without an end when it is empty. Max is only for a
 * user the server says is a test account.
 */
export async function grantPlan(
  _previous: GrantPlanState,
  form: FormData,
): Promise<GrantPlanState> {
  const userId = parseUserId(form.get("user"));
  const plan = form.get("plan");
  const endsOn = form.get("ends_on");
  if (userId === null || (plan !== "pro" && plan !== "max" && plan !== "special")) {
    return { message: failureMessages.malformed };
  }
  let endsAt: string | null = null;
  if (typeof endsOn === "string" && endsOn !== "") {
    const date = /^(\d{4})-(\d{2})-(\d{2})$/.exec(endsOn);
    if (plan === "pro" || !date) {
      return { message: "끝나는 날은 프로와 스페셜에만 정할 수 있어요." };
    }
    const timeZone = await adminTimeZone();
    // Noon UTC falls on the same calendar date in every zone within 11 hours of UTC.
    const noon = Date.UTC(Number(date[1]), Number(date[2]) - 1, Number(date[3]), 12);
    endsAt = new Date(studyDayEnd(studyDayStart(noon, timeZone), timeZone)).toISOString();
  }
  if (plan === "max") {
    const refusal = await refuseUnlessTest(userId);
    if (refusal !== null) return { message: refusal };
  }
  const result = await call("admin_grant_plan", { user_id: userId, plan, ends_at: endsAt });
  if ("failure" in result) return { message: failureMessages[result.failure] };
  switch (result.data) {
    case "granted":
      refresh();
      return { message: granted[plan] };
    case "bad_plan":
      return { message: "끝나는 날은 오늘 이후로 정해 주세요." };
    case "no_user":
      return { message: "없는 사용자예요." };
    default:
      return { message: failureMessages.unreadable };
  }
}

/** Why [userId] may not be put on Max: it is no test account, or its mark could not be read; null where it may. */
async function refuseUnlessTest(userId: string): Promise<string | null> {
  const read = await call("admin_user", { user_id: userId });
  if ("failure" in read) return failureMessages[read.failure];
  if (!Array.isArray(read.data)) return failureMessages.unreadable;
  if (read.data.length === 0) return "없는 사용자예요.";
  const test = field(read.data[0], "test");
  if (typeof test !== "boolean") return failureMessages.unreadable;
  return test ? null : "프로는 시험 계정에만 지정할 수 있어요.";
}
