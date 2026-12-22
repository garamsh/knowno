import type { NextRequest } from "next/server";

import { createClient } from "@/supabase/server";

/**
 * Where Google sign-in returns through Supabase Auth: exchanges the code for a session
 * cookie and opens the app, or opens `/login` with the reason.
 */
export async function GET(request: NextRequest) {
  const params = request.nextUrl.searchParams;
  const code = params.get("code");

  if (!code) {
    // Supabase sends `error` instead of a code: `user_banned` for a suspended account (ADR 0072),
    // otherwise `access_denied` is the user cancelling at Google.
    if (params.get("error_code") === "user_banned") return open("/login?error=suspended");
    return open(
      params.get("error") === "access_denied" ? "/login?error=cancelled" : "/login?error=failed",
    );
  }

  const supabase = await createClient();
  const { error } = await supabase.auth.exchangeCodeForSession(code);
  if (error) {
    return open(error.code === "user_banned" ? "/login?error=suspended" : "/login?error=failed");
  }
  return open("/");
}

/**
 * Sends the browser to [path] on the host it asked. The request's URL names the address the
 * standalone server listens on, such as `0.0.0.0:3000`, so no absolute URL is built from it.
 */
function open(path: string): Response {
  return new Response(null, { status: 307, headers: { Location: path } });
}
