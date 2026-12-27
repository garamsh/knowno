import { loadMarkupEngine } from "@/design/markup-engine";

import type { CellsDraft } from "./authoring";
import { isOtherUser, ownerHeader } from "./import-owner";
import { parseRefinement, type RefineAsk, type RefineFailure, type Refinement } from "./refinement";

/**
 * Asks for [ask] of [cards], made of the photos of [sets] in [owner]'s import, and answers what
 * came back or why nothing did, `otherUser` once the browser is signed in as another; null once it
 * was stopped through [signal].
 */
export async function refineCards(
  cards: CellsDraft[],
  ask: RefineAsk,
  sets: string[],
  owner: string,
  signal: AbortSignal,
): Promise<Refinement | { failure: RefineFailure } | "otherUser" | null> {
  try {
    await loadMarkupEngine();
    const { material, wanted } = await written(ask);
    const response = await fetch("/api/photo-cards/refine", {
      method: "POST",
      headers: { "Content-Type": "application/json", [ownerHeader]: owner },
      body: JSON.stringify({ set_ids: sets, cards, ask: wanted, ...(material && { material }) }),
      signal,
    });
    const body: unknown = await response.json().catch(() => null);
    if (!signal.aborted && isOtherUser(response.status, body)) return "otherUser";
    return signal.aborted ? null : parseRefinement(response.status, body, cards);
  } catch {
    return signal.aborted ? null : { failure: "offline" };
  }
}

/** [ask] as the function takes it, its photo in base64. */
async function written(ask: RefineAsk) {
  if (ask.kind === "text") return { wanted: ask };
  const wanted = { kind: ask.kind };
  if (ask.kind !== "more") return { wanted };
  const { material } = ask;
  if (material.kind === "text") return { wanted, material };
  return { wanted, material: { kind: "photo", image: await base64Of(material.photo) } };
}

/** [file]'s bytes in base64, exactly as they are. */
function base64Of(file: File): Promise<string> {
  const { promise, resolve, reject } = Promise.withResolvers<string>();
  const reader = new FileReader();
  reader.onload = () => {
    resolve(typeof reader.result === "string" ? reader.result.replace(/^[^,]*,/u, "") : "");
  };
  reader.onerror = () => {
    reject(reader.error ?? new Error("the photo cannot be read"));
  };
  reader.readAsDataURL(file);
  return promise;
}
