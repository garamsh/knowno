import {
  combineChunks,
  type CookieMethodsServer,
  createServerClient,
  stringFromBase64URL,
} from "@supabase/ssr";

import { env } from "@/env";

type Cookie = { name: string; value: string };

/** The server's Supabase client over [cookies], the one way the server reads a session from them. */
export function createSessionClient(cookies: {
  getAll: () => Cookie[];
  setAll: NonNullable<CookieMethodsServer["setAll"]>;
}) {
  return createServerClient(env.supabaseUrl, env.supabasePublishableKey, {
    cookies: { getAll: () => ownSessionCookies(cookies.getAll()), setAll: cookies.setAll },
  });
}

/** A cookie `@supabase/ssr` keeps a session in, whole or in numbered chunks. */
const sessionCookie = /^(sb-.+-auth-token)(?:\.\d+)?$/u;
const encoded = "base64-";

/**
 * [cookies] with the value of a session emptied where its access token was issued to a program the
 * user connected, which the token's `client_id` claim says: only the user's own sign-in is a
 * session here (ADR 0374). The names stay, so signing in writes over every chunk.
 */
async function ownSessionCookies(cookies: Cookie[]): Promise<Cookie[]> {
  const refused = new Set<string>();
  const keys = new Set(cookies.flatMap(({ name }) => sessionCookie.exec(name)?.[1] ?? []));
  for (const key of keys) {
    const kept = await combineChunks(
      key,
      (name) => cookies.find((cookie) => cookie.name === name)?.value,
    );
    if (kept !== null && isConnectedProgram(kept)) refused.add(key);
  }
  return cookies.map((cookie) =>
    refused.has(sessionCookie.exec(cookie.name)?.[1] ?? "") ? { ...cookie, value: "" } : cookie,
  );
}

/** Whether the session [kept] in a cookie holds a token with a `client_id` claim. */
function isConnectedProgram(kept: string): boolean {
  try {
    const session: unknown = JSON.parse(
      kept.startsWith(encoded) ? stringFromBase64URL(kept.slice(encoded.length)) : kept,
    );
    const token = field(session, "access_token");
    if (typeof token !== "string") return false;
    return (
      field(JSON.parse(stringFromBase64URL(token.split(".")[1] ?? "")), "client_id") !== undefined
    );
  } catch {
    // What cannot be read is no session to @supabase/ssr or no token to Supabase Auth.
    return false;
  }
}

function field(value: unknown, name: string): unknown {
  return typeof value === "object" && value !== null
    ? (value as Record<string, unknown>)[name]
    : undefined;
}
