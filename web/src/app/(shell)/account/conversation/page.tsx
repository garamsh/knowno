import type { Metadata } from "next";
import { Suspense } from "react";

import { AssistantChat, readOwner } from "@/features/assistant";

import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { Skeleton, SkeletonLine } from "@/design/skeleton";

export const metadata: Metadata = { title: "지난 대화 · 알아몰라" };

async function PastConversation() {
  const owner = await readOwner();
  if (owner === null) return <ReadFailureMessage message={unreachableMessage} next="retry" />;
  // Another account signing in reads its own conversation, whatever this page held.
  return <AssistantChat key={owner} owner={owner} allowance={null} past />;
}

/**
 * 지난 대화, opened from 설정 (ADR 0313): the conversation this browser keeps from before the chat was
 * put away, so the server reads only whose it is, under a skeleton of the page's bar.
 */
export default function PastConversationPage() {
  return (
    <Suspense
      fallback={
        <Skeleton
          status="지난 대화를 불러오는 중이에요."
          className="fixed inset-x-0 top-0 bottom-0 z-20 flex flex-col bg-ground lg:left-60"
        >
          <div className="mx-auto flex w-full max-w-study items-center justify-center px-gutter py-4">
            <SkeletonLine text="text-body-strong" width="w-16" />
          </div>
        </Skeleton>
      }
    >
      <PastConversation />
    </Suspense>
  );
}
