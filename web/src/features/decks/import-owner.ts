import { field } from "@/supabase/row";

/**
 * The header each of an import's requests names the import's user in: a request carries whichever
 * session the browser holds by then, and the Route Handlers refuse it where that is another's.
 */
export const ownerHeader = "Import-Owner";

/** Whether an answer of [status] and [body] refuses a request as another user's import. */
export function isOtherUser(status: unknown, body: unknown): boolean {
  return status === 403 && field(body, "error") === "other_user";
}
