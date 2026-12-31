import "server-only";

import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { createClient } from "@/supabase/server";

import { defaultDailyMinutes, maxDailyMinutes, minDailyMinutes } from "./queue";

/**
 * The daily study minutes the user set, read from its own `study_settings` row, or
 * `defaultDailyMinutes` with none.
 */
export async function readDailyMinutes(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
): Promise<{ dailyMinutes: number } | { failure: ServerFailure | "unreadable" }> {
  const read = await supabase
    .from("study_settings")
    .select("daily_minutes")
    .eq("user_id", userId)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs))
    .maybeSingle();
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  if (read.data === null) return { dailyMinutes: defaultDailyMinutes };
  const minutes = field(read.data, "daily_minutes");
  return typeof minutes !== "number" ||
    !Number.isInteger(minutes) ||
    minutes < minDailyMinutes ||
    minutes > maxDailyMinutes
    ? { failure: "unreadable" }
    : { dailyMinutes: minutes };
}
