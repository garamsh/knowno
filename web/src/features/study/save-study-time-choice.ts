"use server";

import { refresh } from "next/cache";

import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

type Saved = { saved: true } | { saved: false; failure: ServerFailure };

/** Stores the daily study minutes the signed-in user picked, as of now (ADR 0377). */
export async function saveStudyTimeChoice(minutes: number): Promise<Saved> {
  // A server action's argument is whatever the request holds.
  if (!Number.isInteger(minutes) || minutes < 10 || minutes > 1440 || minutes % 5 !== 0) {
    return { saved: false, failure: "rejected" };
  }
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return { saved: false, failure: session.failure };
  const saved = await supabase
    .rpc("save_study_time_choice", { minutes, updated_at: new Date().toISOString() })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (saved.error) return { saved: false, failure: classifyFailure(saved.error, saved.status) };
  refresh();
  return { saved: true };
}
