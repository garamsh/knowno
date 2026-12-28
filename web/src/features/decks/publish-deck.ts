"use server";

import { refresh } from "next/cache";

import { env } from "@/env";
import { requestTimeoutMs } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { parseDeckId } from "./library";
import { refusalSentence } from "./refusal";
import { characters, maxDescriptionLength, parseDisplayName, parseSubject } from "./publishing";

/** What a publish or unpublish came to: saved; refused with a sentence; or, for a note still being checked, waiting. */
type Outcome = { saved: true } | { saved: false; message: string; waiting?: true };

/** The phone's `sharingFailed`, for a write the server refused or left unanswered. */
const failed = "지금은 처리할 수 없어요. 잠시 후 다시 시도해 주세요.";
const gone = "이 노트는 삭제됐어요. 다른 노트를 골라 주세요.";
const refused = "이 노트는 공개할 수 없어요.";
const reservedName = "이 이름은 쓸 수 없어요. 다른 이름을 적어 주세요.";
/** What the sheet says while the server checks the note or an admin holds it. */
const waiting = "노트를 확인하고 있어요. 확인이 끝나면 공개돼요.";

/**
 * Publishes the signed-in user's live deck [id] with [description], trimmed, none when empty,
 * at most 300 characters, as the phone's publish sheet does; first stores [name] as the user's
 * display name, 2 to 20 characters, when the user has none yet and gave one, and stops there
 * when the server refuses it; then stores [subject] where one is given, alone, so the note's edit
 * time stays. No web write makes a deck public: `publish-note` records the
 * request, screens the note and answers its state, and only `public` is saved; `checking` and
 * `held` come back as waiting, `refused` with its reason.
 */
export async function publishDeck(
  id: string,
  description: string,
  name?: string,
  subject?: string,
): Promise<Outcome> {
  const deckId = parseDeckId(id);
  const text = typeof description === "string" ? description.trim() : null;
  const displayName = name === undefined ? undefined : parseDisplayName(name);
  const about = subject === undefined ? undefined : parseSubject(subject);
  if (
    !deckId ||
    text === null ||
    characters(text) > maxDescriptionLength ||
    displayName === null ||
    about === null
  )
    return { saved: false, message: failed };
  const client = await createClient();
  const session = await readUserId(client);
  if ("failure" in session) return { saved: false, message: "다시 로그인해 주세요" };
  if (displayName !== undefined) {
    // user_id is the caller by the column's default, as the phone writes it.
    const profile = await client
      .from("profiles")
      .upsert({ display_name: displayName }, { onConflict: "user_id" })
      .abortSignal(AbortSignal.timeout(requestTimeoutMs));
    if (profile.error) {
      // The server keeps the service's own name from users, as server-sharing.md §Public decks says.
      const reserved = profile.error.message === "reserved_display_name";
      return { saved: false, message: reserved ? reservedName : failed };
    }
  }
  if (about !== undefined) {
    const stored = await writeDeck(client, deckId, session.userId, { subject: about });
    if (!stored.saved) return stored;
  }
  const token = (await client.auth.getSession()).data.session?.access_token;
  if (!token) return { saved: false, message: "다시 로그인해 주세요" };
  let response: Response;
  try {
    response = await fetch(`${env.supabaseUrl.replace(/\/$/u, "")}/functions/v1/publish-note`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        apikey: env.supabasePublishableKey,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ deck_id: deckId, description: text || null }),
      signal: AbortSignal.timeout(requestTimeoutMs),
    });
  } catch {
    return { saved: false, message: failed };
  }
  if (response.status === 401) return { saved: false, message: "다시 로그인해 주세요" };
  if (response.status === 403) return { saved: false, message: refused };
  if (response.status === 404) return { saved: false, message: gone };
  const answer: unknown = response.ok ? await response.json().catch(() => null) : null;
  const state = field(answer, "state");
  if (typeof state !== "string") return { saved: false, message: failed };
  refresh();
  if (state === "public") return { saved: true };
  if (state === "checking" || state === "held")
    return { saved: false, message: waiting, waiting: true };
  if (state === "refused") {
    return {
      saved: false,
      message: refusalSentence(field(answer, "refusal"), field(answer, "findings")),
    };
  }
  return { saved: false, message: failed };
}

/** Makes the signed-in user's live deck [id] private again, keeping its description. */
export async function unpublishDeck(id: string): Promise<Outcome> {
  const deckId = parseDeckId(id);
  if (!deckId) return { saved: false, message: failed };
  const client = await createClient();
  const session = await readUserId(client);
  if ("failure" in session) return { saved: false, message: "다시 로그인해 주세요" };
  const written = await writeDeck(client, deckId, session.userId, {
    visibility: "private",
    published_at: null,
    updated_at: new Date().toISOString(),
  });
  if (written.saved) refresh();
  return written;
}

/** Writes [columns] of the user's live deck. */
async function writeDeck(
  client: Awaited<ReturnType<typeof createClient>>,
  deckId: string,
  userId: string,
  columns: Record<string, string | null>,
): Promise<Outcome> {
  const write = await client
    .from("decks")
    .update(columns)
    .eq("id", deckId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .select("id")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (write.error) return { saved: false, message: failed };
  if (write.data.length === 0) return { saved: false, message: gone };
  return { saved: true };
}
