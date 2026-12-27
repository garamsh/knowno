"use server";

import { requestTimeoutMs } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { maxRefineSets, parseRefineAllowance, type RefineAllowance } from "./refinement";

/**
 * What the user may refine of the cards of [sets]; null, to be taken as nothing, where it is not
 * open to them or cannot be read.
 */
export async function readRefineAllowance(sets: string[]): Promise<RefineAllowance | null> {
  if (!Array.isArray(sets) || sets.length === 0 || sets.length > maxRefineSets) return null;
  const client = await createClient();
  if ("failure" in (await readUserId(client))) return null;
  const answer = await client
    .rpc("refinement_allowance", { set_ids: sets })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  return answer.error ? null : parseRefineAllowance(answer.data);
}
