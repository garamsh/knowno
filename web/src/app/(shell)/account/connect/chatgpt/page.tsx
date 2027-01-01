import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";
import { aiWords, ChatGptConnect } from "@/features/account";

import { ProfileSkeleton } from "../../_components/profile-skeleton";
import { Unlocked } from "../unlocked";

export const metadata: Metadata = { title: "AI 연결 · 알아몰라" };

export default function ConnectChatGptPage() {
  return (
    <SettingsPage title={aiWords.connectTitle("ChatGPT")} back="/account/connect">
      <Suspense fallback={<ProfileSkeleton rows={[1]} />}>
        <Unlocked>
          <ChatGptConnect />
        </Unlocked>
      </Suspense>
    </SettingsPage>
  );
}
