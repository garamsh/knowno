import "server-only";

import { env } from "@/env";

import { createClient } from "./server";
import { readUserId } from "./session";

/** The address of the Edge Function [name], at [path] under it. */
export function functionUrl(name: string, path = ""): string {
  return `${env.supabaseUrl.replace(/\/$/u, "")}/functions/v1/${name}${path}`;
}

/** The headers a JSON request to an Edge Function carries as the user of [token]. */
export function functionHeaders(token: string): Record<string, string> {
  return {
    Authorization: `Bearer ${token}`,
    apikey: env.supabasePublishableKey,
    "Content-Type": "application/json",
  };
}

/** A Route Handler's answer to a request it does not pass on. */
export function refusal(status: number, error: string): Response {
  return Response.json({ error }, { status, headers: { "Cache-Control": "no-store" } });
}

/**
 * Whether a page of another origin sent [request], as the browser says in a header no page can
 * set. A Server Action checks as much itself, and a Route Handler nothing.
 */
export function isFromElsewhere(request: Request): boolean {
  const site = request.headers.get("Sec-Fetch-Site");
  return site !== null && site !== "same-origin";
}

/**
 * The signed-in user's access token, once Supabase Auth has verified the session, or the refusal to
 * answer with: 401 for a session that is none or was rejected, 503 where Supabase could not say,
 * and 403 `other_user` for a session of another user than [owner], where one is named.
 */
export async function readUserToken(
  owner?: string | null,
): Promise<{ token: string } | { refused: Response }> {
  const client = await createClient();
  const user = await readUserId(client);
  if ("failure" in user && user.failure === "unreachable")
    return { refused: refusal(503, "unavailable") };
  if ("userId" in user && owner !== undefined && owner !== user.userId)
    return { refused: refusal(403, "other_user") };
  const token =
    "failure" in user ? undefined : (await client.auth.getSession()).data.session?.access_token;
  return token ? { token } : { refused: refusal(401, "unauthenticated") };
}

/**
 * What a signed-in user's [request] holds, for a Route Handler to pass on as that user: the
 * session is verified first, by `readUserToken` with [owner], and only then the body read, no
 * further than [most] bytes; one past them is refused with 413.
 */
export async function readUserRequest(
  request: Request,
  most: number,
  owner?: string | null,
): Promise<{ token: string; body: Uint8Array<ArrayBuffer> } | { refused: Response }> {
  const session = await readUserToken(owner);
  if ("refused" in session) return session;
  const body = await readUpTo(request, most);
  return body ? { token: session.token, body } : { refused: refusal(413, "too_large") };
}

/** [request]'s body, or null once it is known to be past [most] bytes. */
async function readUpTo(request: Request, most: number): Promise<Uint8Array<ArrayBuffer> | null> {
  if (Number(request.headers.get("Content-Length")) > most) return null;
  const parts: Uint8Array[] = [];
  let size = 0;
  const reader = request.body?.getReader();
  for (let next = await reader?.read(); next && !next.done; next = await reader?.read()) {
    size += next.value.byteLength;
    if (size > most) {
      void reader?.cancel().catch(() => undefined);
      return null;
    }
    parts.push(next.value);
  }
  const body = new Uint8Array(size);
  let at = 0;
  for (const part of parts) {
    body.set(part, at);
    at += part.byteLength;
  }
  return body;
}
