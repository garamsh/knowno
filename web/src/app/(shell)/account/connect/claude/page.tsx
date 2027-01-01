import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";
import { aiWords, ClaudeConnect } from "@/features/account";

import { ProfileSkeleton } from "../../_components/profile-skeleton";
import { Unlocked } from "../unlocked";

export const metadata: Metadata = { title: "AI 연결 · 알아몰라" };

export default function ConnectClaudePage() {
  return (
    <SettingsPage title={aiWords.connectTitle("Claude")} back="/account/connect">
      <Suspense fallback={<ProfileSkeleton rows={[1]} />}>
        <Unlocked>
          <ClaudeConnect />
        </Unlocked>
      </Suspense>
    </SettingsPage>
  );
}
