"use client";

import { ChevronRight } from "lucide-react";
import Link from "next/link";
import { useSyncExternalStore } from "react";

import { Section } from "@/design/section";

import { ownConversation, storedText, subscribeToStored } from "../conversation";

/**
 * 설정's "말랑이": "지난 대화", the way to the conversation this browser keeps for [owner], the
 * account signed in; nothing where it keeps none.
 */
export function PastConversationSection({ owner }: { owner: string }) {
  const stored = useSyncExternalStore(subscribeToStored, storedText, () => null);
  if (ownConversation(stored, owner).turns.length === 0) return null;
  return (
    <Section label="말랑이" id="malangi-section">
      <div className="flex flex-col rounded-group bg-surface">
        <Link
          href="/account/conversation"
          className="pressable flex min-h-cta items-center justify-between gap-3 rounded-group px-4 text-body-strong"
        >
          지난 대화
          <ChevronRight aria-hidden className="size-5" strokeWidth={2} />
        </Link>
      </div>
    </Section>
  );
}
