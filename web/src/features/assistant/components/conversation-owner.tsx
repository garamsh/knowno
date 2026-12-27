"use client";

import { useEffect } from "react";

import { ownsDecks as askOwnsDecks } from "../actions";
import { claimConversation, forgetConversation, setAsideUnnamed } from "../conversation";

/**
 * Leaves this browser no conversation but [owner]'s, the account signed in, and draws nothing.
 * [ownsDecks] stands in for the server in tests.
 */
export function ClaimConversation({
  owner,
  ownsDecks = askOwnsDecks,
}: {
  owner: string;
  ownsDecks?: (ids: string[]) => Promise<boolean | null>;
}) {
  useEffect(() => {
    // A question that fails is asked again on the next page.
    claimConversation(owner, ownsDecks).catch(() => undefined);
  }, [owner, ownsDecks]);
  return null;
}

/**
 * With no account signed in, forgets the kept conversation where its account [left], and sets
 * aside one that names no account. Draws nothing.
 */
export function SignedOutConversation({ left }: { left: boolean }) {
  useEffect(() => {
    if (left) forgetConversation();
    else setAsideUnnamed();
  }, [left]);
  return null;
}
