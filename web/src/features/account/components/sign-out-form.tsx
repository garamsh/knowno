"use client";

import { useActionState } from "react";

import { AppIcon } from "@/design/app-icon";
import { settingsRowClass } from "@/design/settings-list";

import { signOut } from "../actions";

/**
 * The sign-out row, its word alone, showing progress at its end while sign-out runs, and the
 * reason beneath it when sign-out fails.
 */
export function SignOutForm() {
  const [state, action, pending] = useActionState(signOut, { error: null });
  return (
    <form action={action} className="flex flex-col">
      <button
        type="submit"
        disabled={pending}
        aria-busy={pending}
        className={`pressable ${settingsRowClass} justify-between disabled:opacity-50`}
      >
        로그아웃
        {pending && <AppIcon name="reading" className="size-5" />}
      </button>
      {state.error && (
        <p role="alert" className="px-4 pb-3 text-secondary text-dont-know-text">
          {state.error}
        </p>
      )}
    </form>
  );
}
