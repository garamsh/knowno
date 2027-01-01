import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";
import { aiWords, ClaudeByHand } from "@/features/account";

import { ProfileSkeleton } from "../../../_components/profile-skeleton";
import { Unlocked } from "../../unlocked";

export const metadata: Metadata = { title: "AI 연결 · 알아몰라" };

export default function ClaudeByHandPage() {
  return (
    <SettingsPage title={aiWords.byHandTitle} back="/account/connect/claude">
      <Suspense fallback={<ProfileSkeleton rows={[1]} />}>
        <Unlocked>
          <ClaudeByHand />
        </Unlocked>
      </Suspense>
    </SettingsPage>
  );
}
