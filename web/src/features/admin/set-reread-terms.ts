"use server";

import { refresh } from "next/cache";

import { call, failureMessages } from "./action-call";
import { parsePlanId } from "./read-admin";

/** What a plan's reread form shows after an attempt. */
export type RereadTermsState = { message: string | null };

const outOfRange = "한도는 0에서 1,000 사이의 정수로 적거나 비워 주세요.";

/** The form's [name] as a limit: null for none when it is empty, undefined when it is no limit. */
function limit(form: FormData, name: string): number | null | undefined {
  const value = form.get(name);
  if (typeof value !== "string") return undefined;
  if (value.trim() === "") return null;
  return /^\d{1,4}$/.test(value.trim()) && Number(value) <= 1000 ? Number(value) : undefined;
}

/**
 * Sets whether the form's `plan` may read a photo again (`open`) and its `month_limit` and
 * `day_limit`, an empty one none. The server checks the role and the range, and records it.
 */
export async function setRereadTerms(
  _previous: RereadTermsState,
  form: FormData,
): Promise<RereadTermsState> {
  const plan = parsePlanId(form.get("plan"));
  if (plan === null) return { message: failureMessages.malformed };
  const month = limit(form, "month_limit");
  const day = limit(form, "day_limit");
  if (month === undefined || day === undefined) return { message: outOfRange };
  const result = await call("admin_set_reread_terms", {
    plan,
    open: form.get("open") === "on",
    month_limit: month,
    day_limit: day,
  });
  if ("failure" in result) return { message: failureMessages[result.failure] };
  switch (result.data) {
    case "set":
      refresh();
      return { message: "다시 읽기 설정을 저장했어요." };
    case "unchanged":
      return { message: "지금 설정과 같아요." };
    case "bad_terms":
      return { message: outOfRange };
    case "bad_plan":
      return { message: failureMessages.malformed };
    default:
      return { message: failureMessages.unreadable };
  }
}
