import type { Metadata } from "next";

import { SettingsGroup, SettingsLink, SettingsPage } from "@/design/settings-list";

export const metadata: Metadata = { title: "앱 정보 · 알아몰라" };

/** "앱 정보": the terms and the privacy policy. The web has no version to show. */
export default function AboutPage() {
  return (
    <SettingsPage title="앱 정보">
      <SettingsGroup>
        <SettingsLink href="/terms" title="이용약관" />
        <SettingsLink href="/privacy" title="개인정보 처리방침" />
      </SettingsGroup>
    </SettingsPage>
  );
}
