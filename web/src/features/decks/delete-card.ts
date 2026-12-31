"use server";

// Importing this lets the server read card text through the engine (ADR 0209).
import "@/design/markup-engine-server";
import { refresh } from "next/cache";

import { requestTimeoutMs } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { parseCardId } from "./library";
import { releaseUnheld } from "./media";
import { mediaOfRow } from "./row-media";

/**
 * Deletes the signed-in user's live card [id] as the clients do (ADR 0149): a tombstone of
 * `deleted_at` and `updated_at` at one time. Then it releases the card's photos and sounds that no
 * live deck or card of the user's holds; a release that fails leaves the deletion standing.
 */
export async function deleteCard(
  id: string,
): Promise<{ deleted: true } | { deleted: false; message: string }> {
  const gone = {
    deleted: false,
    message: "카드를 찾을 수 없어요. 노트를 다시 열어 주세요.",
  } as const;
  const cardId = parseCardId(id);
  if (!cardId) return gone;
  const client = await createClient();
  const session = await readUserId(client);
  if ("failure" in session) return { deleted: false, message: "다시 로그인해 주세요" };
  const { userId } = session;
  const now = new Date().toISOString();
  const card = await client
    .from("cards")
    .update({ deleted_at: now, updated_at: now })
    .eq("id", cardId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .select("front, back, template, template_version")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (card.error)
    return { deleted: false, message: "카드를 삭제하지 못했어요. 다시 시도해 주세요." };
  refresh();
  if (card.data.length === 0) return gone;

  const kept = await releaseUnheld(client, userId, card.data.flatMap(mediaOfRow));
  if (kept.length > 0) console.error(`deleteCard: media not released: ${kept.join(",")}`);
  return { deleted: true };
}
