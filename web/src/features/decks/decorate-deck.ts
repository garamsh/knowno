"use server";

import { refresh } from "next/cache";

import { requestTimeoutMs } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { chosenCoverKey, parseCover } from "./cover";
import { parseDeckId } from "./library";
import { parseMediaId, releaseUnheld } from "./media";

const gone = "이 노트는 삭제됐어요. 다른 노트를 골라 주세요.";
const failed = "노트를 꾸미지 못했어요. 다시 시도해 주세요.";

/**
 * Stores 노트 꾸미기's choice on the signed-in user's live deck [id], as the phone's sheet does:
 * [cover], or null to keep the deck's own, and with [removePhoto] the note's photo let go
 * (ADR 0325). The deck is written first, and the photo released after, unless another live deck
 * or card holds it.
 */
export async function decorateDeck(
  id: string,
  cover: string | null,
  removePhoto: boolean,
): Promise<{ saved: true } | { saved: false; message: string }> {
  const deckId = parseDeckId(id);
  const chosen = parseCover(cover);
  if (!deckId || (cover !== null && !chosen) || typeof removePhoto !== "boolean")
    return { saved: false, message: failed };
  const client = await createClient();
  const session = await readUserId(client);
  if ("failure" in session) return { saved: false, message: "다시 로그인해 주세요" };
  const { userId } = session;
  const stored = await client
    .from("decks")
    .select("image_media_id")
    .eq("id", deckId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (stored.error) return { saved: false, message: failed };
  if (stored.data.length === 0) return { saved: false, message: gone };
  if (!chosen && !removePhoto) return { saved: true };
  const write = await client
    .from("decks")
    .update({
      ...(chosen && { icon: chosenCoverKey(chosen) }),
      ...(removePhoto && { image_media_id: null }),
      updated_at: new Date().toISOString(),
    })
    .eq("id", deckId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .select("id")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (write.error || write.data.length === 0)
    return { saved: false, message: write.error ? failed : gone };
  const photo = parseMediaId(field(stored.data[0], "image_media_id"));
  if (removePhoto && photo) {
    const kept = await releaseUnheld(client, userId, [photo]);
    if (kept.length > 0) console.error(`decorateDeck: media not released: ${kept.join(",")}`);
  }
  refresh();
  return { saved: true };
}
