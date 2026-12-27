import "server-only";

import { env } from "@/env";
import { requestTimeoutMs } from "@/supabase/failure";
import { field } from "@/supabase/row";

import { adminToken } from "./trial";

/** How OpenRouter and the stored key stood when `admin-status` last asked (ADR 0296). */
export type ProviderStatus =
  | {
      state: "ok";
      latencyMs: number;
      /** What the key may still spend, null for a key without a limit. */
      remainingUsd: number | null;
      monthUsd: number;
    }
  | { state: "no_key" | "unreachable" | "unreadable" }
  | { state: "refused"; status: number };

/**
 * The provider's status from the `admin-status` function, as the signed-in admin; null when the
 * function gave none.
 */
export async function readProviderStatus(): Promise<ProviderStatus | null> {
  const admin = await adminToken();
  if ("message" in admin) return null;
  try {
    const response = await fetch(`${env.supabaseUrl}/functions/v1/admin-status`, {
      method: "POST",
      headers: { apikey: env.supabasePublishableKey, Authorization: `Bearer ${admin.token}` },
      signal: AbortSignal.timeout(requestTimeoutMs),
    });
    if (!response.ok) return null;
    return parseStatus(field(await response.json(), "openrouter"));
  } catch {
    // No answer in time, or one that is not JSON: the page says the status could not be read.
    return null;
  }
}

function parseStatus(value: unknown): ProviderStatus | null {
  const state = field(value, "state");
  if (state === "no_key" || state === "unreachable" || state === "unreadable") return { state };
  if (state === "refused") {
    const status = field(value, "status");
    return typeof status === "number" ? { state, status } : null;
  }
  if (state !== "ok") return null;
  const latencyMs = field(value, "latency_ms");
  const remainingUsd = field(value, "remaining_usd");
  const monthUsd = field(value, "month_usage_usd");
  if (typeof latencyMs !== "number" || typeof monthUsd !== "number") return null;
  if (remainingUsd !== null && typeof remainingUsd !== "number") return null;
  return { state, latencyMs, remainingUsd, monthUsd };
}
