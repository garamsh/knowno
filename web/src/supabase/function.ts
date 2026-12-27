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
 * answer with: 401 for a session that is none or was rejected, 503 where Supabase could not say.
 */
export async function readUserToken(): Promise<{ token: string } | { refused: Response }> {
  const client = await createClient();
  const user = await readUserId(client);
  if ("failure" in user && user.failure === "unreachable")
    return { refused: refusal(503, "unavailable") };
  const token =
    "failure" in user ? undefined : (await client.auth.getSession()).data.session?.access_token;
  return token ? { token } : { refused: refusal(401, "unauthenticated") };
}
