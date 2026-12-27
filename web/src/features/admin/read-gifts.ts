import "server-only";

import { classifyFailure, requestTimeoutMs } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";

import type { GiftKind } from "./gift-terms";
import type { AdminRead } from "./read-admin";

/** Days of Plus or photos an admin gave a user (ADR 0308). */
export type UserGift = {
  id: number;
  kind: GiftKind;
  amount: number;
  /** The photos drawn from a photo gift; null for Plus days. */
  used: number | null;
  startsAt: number;
  endsAt: number;
  reason: string;
  givenByEmail: string | null;
  createdAt: number;
  revokedAt: number | null;
};

function parseGift(row: unknown): UserGift | null {
  const id = field(row, "id");
  const kind = field(row, "kind");
  const amount = field(row, "amount");
  const used = field(row, "used");
  const startsAt = parseTime(field(row, "starts_at"));
  const endsAt = parseTime(field(row, "ends_at"));
  const reason = field(row, "reason");
  const givenByEmail = field(row, "given_by_email");
  const createdAt = parseTime(field(row, "created_at"));
  const revoked = field(row, "revoked_at");
  const revokedAt = revoked === null ? null : parseTime(revoked);
  if (typeof id !== "number" || typeof amount !== "number" || typeof reason !== "string")
    return null;
  if (kind !== "plus" && kind !== "photos") return null;
  if (used !== null && typeof used !== "number") return null;
  if (givenByEmail !== null && typeof givenByEmail !== "string") return null;
  if (startsAt === null || endsAt === null || createdAt === null) return null;
  if (revoked !== null && revokedAt === null) return null;
  return {
    id,
    kind,
    amount,
    used,
    startsAt,
    endsAt,
    reason,
    givenByEmail,
    createdAt,
    revokedAt,
  };
}

/** Every gift of the user, newest first, or `missing` where this server gives no gifts. */
export async function readGifts(userId: string): Promise<AdminRead<UserGift[] | "missing">> {
  const supabase = await createClient();
  const result = await supabase
    .rpc("admin_user_gifts", { user_id: userId })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (result.error) {
    // PostgREST's code for a function it does not have.
    if (result.error.code === "PGRST202") return { data: "missing" };
    return { failure: classifyFailure(result.error, result.status) };
  }
  const data: unknown = result.data;
  if (!Array.isArray(data)) return { failure: "unreadable" };
  const gifts: UserGift[] = [];
  for (const row of data as unknown[]) {
    const gift = parseGift(row);
    if (gift === null) return { failure: "unreadable" };
    gifts.push(gift);
  }
  return { data: gifts };
}
