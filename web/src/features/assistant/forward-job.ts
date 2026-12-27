import "server-only";

import { env } from "@/env";
import { readUserToken, refusal } from "@/supabase/function";

import { assistantUrl } from "./forward-message";
import { isUuid } from "./uuid";

/** How long the function may take to answer a poll or a cancel. */
export const jobTimeoutMs = 15_000;

/**
 * Asks the function how far the photo job [id] has read (`assistant.md` §Photo jobs), as the
 * verified user, and answers with its status and body. A visitor not signed in is answered `401`
 * and an id that is no uuid `404`, neither calling the function.
 */
export async function forwardJobPoll(id: string): Promise<Response> {
  if (!isUuid(id)) return refusal(404, "not_found");
  const session = await readUserToken();
  if ("refused" in session) return session.refused;
  let upstream: Response;
  try {
    upstream = await fetch(assistantUrl(`/jobs/${id}`), {
      headers: { Authorization: `Bearer ${session.token}`, apikey: env.supabasePublishableKey },
      signal: AbortSignal.timeout(jobTimeoutMs),
    });
  } catch {
    return refusal(503, "unavailable");
  }
  return new Response(await upstream.text(), {
    status: upstream.status,
    headers: {
      "Content-Type": upstream.headers.get("Content-Type") ?? "application/json",
      "Cache-Control": "no-store",
    },
  });
}
