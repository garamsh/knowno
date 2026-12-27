"use client";

import { type ReactNode, useActionState } from "react";

import type { ActionResult } from "../action-call";
import { setTestAccounts } from "../set-test-accounts";
import { button } from "./admin-section";

/**
 * The users' list as a form: the accounts ticked in [children], boxes named `user`, are marked as
 * test accounts or unmarked together.
 */
export function TestAccountForm({ children }: { children: ReactNode }) {
  const [result, action, pending] = useActionState<ActionResult | null, FormData>(
    (_previous, form) =>
      setTestAccounts(
        form.getAll("user").filter((id): id is string => typeof id === "string"),
        form.get("test") === "1",
      ),
    null,
  );
  return (
    <form action={action} className="flex flex-col gap-3.5">
      {children}
      <div className="flex flex-wrap items-center gap-2">
        <span className="text-caption text-muted">고른 계정을</span>
        <button type="submit" name="test" value="1" disabled={pending} className={button.row}>
          시험 계정으로 표시
        </button>
        <button type="submit" name="test" value="0" disabled={pending} className={button.row}>
          시험 표시 풀기
        </button>
        <p role="status" className="text-caption text-muted empty:hidden">
          {result?.message}
        </p>
      </div>
    </form>
  );
}
