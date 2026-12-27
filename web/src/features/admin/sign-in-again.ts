"use server";

import { cookies } from "next/headers";

import { hosts } from "@/env";
import { signOut, type SignOutState } from "@/features/account/actions";
import { adminReturnCookie, adminReturnPath, adminReturnSeconds } from "@/supabase/admin-return";

/**
 * Signs this browser out to `/login`, as `signOut` does, keeping [from], the admin page the
 * admin stands on, for the proxy to open after the new sign-in.
 */
export async function signInAgain(previous: SignOutState, from: string): Promise<SignOutState> {
  const store = await cookies();
  const path = adminReturnPath(from);
  if (path !== null) {
    store.set(adminReturnCookie, path, {
      httpOnly: true,
      sameSite: "lax",
      secure: hosts().admin.origin.startsWith("https:"),
      path: "/",
      maxAge: adminReturnSeconds,
    });
  }
  const state = await signOut(previous);
  // Reached only where signing out failed: the admin stays on the page.
  store.delete(adminReturnCookie);
  return state;
}
