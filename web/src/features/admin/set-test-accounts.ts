"use server";

import { refresh } from "next/cache";

import { type ActionResult, call, failureMessages, parseUserId, refused } from "./action-call";

/**
 * Marks each of [userIds] as a test account, or unmarks it, one server call each; an account
 * already so is left as it is.
 */
export async function setTestAccounts(userIds: string[], test: boolean): Promise<ActionResult> {
  // Both arguments crossed the network, whatever their declared types.
  const ids = Array.isArray(userIds) ? userIds.map(parseUserId) : [];
  if (ids.length === 0) return { changed: false, message: "계정을 골라 주세요." };
  if (ids.length > 100 || typeof test !== "boolean") return refused("malformed");
  let changed = 0;
  for (const id of ids) {
    if (id === null) return refused("malformed");
    const result = await call("admin_set_test_account", { user_id: id, test });
    if ("failure" in result || typeof result.data !== "boolean") {
      if (changed > 0) refresh();
      const reason = failureMessages["failure" in result ? result.failure : "unreadable"];
      return {
        changed: changed > 0,
        message: `${String(changed)}명을 바꾼 뒤 멈췄어요. ${reason}`,
      };
    }
    if (result.data) changed += 1;
  }
  if (changed === 0) return { changed: false, message: "바뀐 계정이 없어요." };
  refresh();
  return {
    changed: true,
    message: test
      ? `${String(changed)}명을 시험 계정으로 표시했어요.`
      : `${String(changed)}명의 시험 표시를 풀었어요.`,
  };
}
