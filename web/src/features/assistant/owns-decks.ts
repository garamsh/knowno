"use server";

import { requestTimeoutMs } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { isUuid } from "./uuid";

/** The most notes one question asks about; a conversation's first ones answer for it. */
const maxDecks = 100;

/**
 * Whether every note of [ids] is or was the verified user's, a deleted one included, or null where
 * it cannot be read. The ids crossed the network, so each is read before it joins the query.
 */
export async function ownsDecks(ids: unknown): Promise<boolean | null> {
  if (!Array.isArray(ids)) return null;
  const asked = [
    ...new Set(
      ids
        .filter((id): id is string => typeof id === "string" && isUuid(id))
        .map((id) => id.toLowerCase()),
    ),
  ].slice(0, maxDecks);
  if (asked.length === 0) return true;
  const client = await createClient();
  const user = await readUserId(client);
  if ("failure" in user) return null;
  const read = await client
    .from("decks")
    .select("id")
    .eq("user_id", user.userId)
    .in("id", asked)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  return read.error ? null : read.data.length === asked.length;
}
