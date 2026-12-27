"use server";

import { requestTimeoutMs } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { maxRefineSets } from "./refinement";
import { parseRereadAllowance, type RereadAllowance } from "./reread";

/**
 * Which photos of the cards of [sets] the user may have read again; null, to be taken as none,
 * where that is not open to them or cannot be read.
 */
export async function readRereadAllowance(sets: string[]): Promise<RereadAllowance | null> {
  if (!Array.isArray(sets) || sets.length === 0 || sets.length > maxRefineSets) return null;
  const client = await createClient();
  if ("failure" in (await readUserId(client))) return null;
  const answer = await client
    .rpc("reread_allowance", { set_ids: sets })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  return answer.error ? null : parseRereadAllowance(answer.data);
}
