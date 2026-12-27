import type { Metadata } from "next";
import { redirect } from "next/navigation";
import { Suspense } from "react";

import { AssistantChat, chatOffered, readAllowance, readOwner } from "@/features/assistant";

import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { Skeleton, SkeletonLine } from "@/design/skeleton";

export const metadata: Metadata = { title: "말랑이 · 알아몰라" };

async function Chat() {
  const [owner, allowance] = await Promise.all([readOwner(), readAllowance()]);
  if (owner === null) return <ReadFailureMessage message={unreachableMessage} next="retry" />;
  // Another account signing in starts its own chat, whatever this one held.
  return <AssistantChat key={owner} owner={owner} allowance={allowance} />;
}

/**
 * 말랑이's chat (#722): the conversation is this browser's, so the server reads only whose it is
 * and the day's tokens left, under a skeleton of the chat's bar and message field. While the web
 * does not offer the chat, the address leads to 홈.
 */
export default function AssistantPage() {
  if (!chatOffered) redirect("/");
  return (
    <Suspense
      fallback={
        <Skeleton
          status="말랑이를 불러오는 중이에요."
          className="fixed inset-x-0 top-0 bottom-0 z-20 flex flex-col justify-between bg-ground lg:left-60"
        >
          <div className="mx-auto flex w-full max-w-study items-center gap-2 px-gutter py-2">
            <span className="size-tap-target" />
            <span className="flex flex-1 justify-center">
              <SkeletonLine text="text-body-strong" width="w-16" />
            </span>
            <span className="size-tap-target" />
          </div>
          <div className="mx-auto w-full max-w-study px-gutter pb-4">
            <span className="block min-h-cta rounded-field bg-surface" />
          </div>
        </Skeleton>
      }
    >
      <Chat />
    </Suspense>
  );
}
