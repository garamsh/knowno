import "server-only";

import { requestTimeoutMs } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

/**
 * The daily study minutes the signed-in user picked (ADR 0377). Null where none was picked, and
 * where it cannot be read.
 */
export async function readStudyTimeChoice(): Promise<number | null> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return null;
  const read = await supabase
    .from("study_time_choices")
    .select("minutes")
    .eq("user_id", session.userId)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return null;
  const minutes = field((read.data as unknown[])[0], "minutes");
  return typeof minutes === "number" ? minutes : null;
}
