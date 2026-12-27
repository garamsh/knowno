"use server";

import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";
import { field } from "@/supabase/row";
import { readMyPlan } from "@/features/account";
import { requestTimeoutMs } from "@/supabase/failure";

import { type Allowance, defaultPick } from "./photo-allowance";

/** Reads the same allowance as the phone, or null while the read fails; the extraction function enforces the quota. */
export async function readAllowance(): Promise<Allowance | null> {
  const client = await createClient();
  if ("failure" in (await readUserId(client))) return null;
  const [result, plan] = await Promise.all([
    client.rpc("extraction_allowance").abortSignal(AbortSignal.timeout(requestTimeoutMs)),
    readMyPlan().catch(() => null),
  ]);
  const row: unknown = Array.isArray(result.data) ? result.data[0] : null;
  const limit = field(row, "photo_limit");
  const used = field(row, "used");
  const period = field(row, "period");
  if (
    result.error ||
    (limit !== null && (typeof limit !== "number" || !Number.isInteger(limit) || limit < 0)) ||
    typeof used !== "number" ||
    !Number.isInteger(used) ||
    used < 0 ||
    (period !== "day" && period !== "month")
  )
    return null;
  const picked = field(row, "pick_photos");
  const pick = isCount(picked) ? picked : defaultPick;
  const pages = field(row, "pick_pdf_pages");
  const maxMb = field(row, "pdf_max_mb");
  const pdf =
    field(row, "pdf_open") === true && isCount(pages) && isCount(maxMb) ? { pages, maxMb } : null;
  if (limit === null) return { kind: "unlimited", pick, pdf };
  const free = plan?.plan === "free" && plan.source === "none";
  return { kind: "limited", remaining: Math.max(0, limit - used), limit, period, pick, pdf, free };
}

/** Whether [value] is a whole number over none. */
function isCount(value: unknown): value is number {
  return typeof value === "number" && Number.isInteger(value) && value > 0;
}
