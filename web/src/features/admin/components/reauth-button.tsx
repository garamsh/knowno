"use client";

import { startTransition, useActionState } from "react";

import type { SignOutState } from "@/features/account/actions";

import { signInAgain } from "../sign-in-again";
import { button } from "./admin-section";

/**
 * "다시 로그인", offered where the server asks for a sign-in within 10 minutes: it signs this
 * browser out and, after the new sign-in, opens this page again. It takes the page's address
 * alone, nothing of the form it may stand in.
 */
export function ReauthButton() {
  const [state, signIn, pending] = useActionState<SignOutState, string>(signInAgain, {
    error: null,
  });
  return (
    <>
      <button
        type="button"
        disabled={pending}
        onClick={() => {
          startTransition(() => {
            signIn(`${window.location.pathname}${window.location.search}`);
          });
        }}
        className={`${button.secondary} self-start`}
      >
        다시 로그인
      </button>
      <p className="text-caption text-muted empty:hidden">{state.error}</p>
    </>
  );
}
