import "server-only";

import {
  functionHeaders,
  functionUrl,
  isFromElsewhere,
  readUserToken,
  refusal,
} from "@/supabase/function";

/**
 * The most a refinement's body may hold on its way through: a photo of 3 MiB in base64 beside the
 * cards the function takes, so the function decides every size it refuses.
 */
const maxBodyBytes = 5 * 1024 * 1024;

/** How long a refinement waits for the function, which answers within 90 s. */
const refinementTimeoutMs = 100_000;

/**
 * Sends a refinement's [request] body to the assistant function as the verified user, and answers
 * with the function's own status and body, passed on as it arrives. The browser going away aborts
 * the call. Logs one line per request, its status and the time to its first byte, never its cards.
 */
export async function forwardRefinement(request: Request): Promise<Response> {
  if (isFromElsewhere(request)) return refusal(403, "forbidden");
  const body = await request.arrayBuffer();
  if (body.byteLength > maxBodyBytes) return refusal(413, "too_large");
  const session = await readUserToken();
  if ("refused" in session) return session.refused;
  const started = Date.now();
  const log = (status: number | "timeout" | "unreachable") => {
    console.info(JSON.stringify({ event: "refine_cards", status, ms: Date.now() - started }));
  };
  try {
    const upstream = await fetch(functionUrl("assistant", "/refine"), {
      method: "POST",
      headers: functionHeaders(session.token),
      body,
      signal: AbortSignal.any([request.signal, AbortSignal.timeout(refinementTimeoutMs)]),
    });
    log(upstream.status);
    return new Response(upstream.body, {
      status: upstream.status,
      headers: {
        "Content-Type": upstream.headers.get("Content-Type") ?? "application/json",
        "Cache-Control": "no-store",
      },
    });
  } catch (cause) {
    const late = cause instanceof DOMException && cause.name === "TimeoutError";
    log(late ? "timeout" : "unreachable");
    return refusal(late ? 504 : 503, "unavailable");
  }
}
