"use client";

import { type ReactNode, useSyncExternalStore } from "react";

import { ownConversation, storedText, subscribeToStored } from "../conversation";

/**
 * [children] only where this browser keeps a conversation with 말랑이 for [owner], the account
 * signed in: 설정's "학습" and the row on it, which on the web hold nothing else.
 */
export function KeptConversation({ owner, children }: { owner: string; children: ReactNode }) {
  const stored = useSyncExternalStore(subscribeToStored, storedText, () => null);
  return ownConversation(stored, owner).turns.length === 0 ? null : children;
}
