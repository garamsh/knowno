import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";

import { ProfileSkeleton } from "../_components/profile-skeleton";
import { Connect } from "./connect";

export const metadata: Metadata = { title: "AI 연결 · 알아몰라" };

export default function ConnectPage({
  searchParams,
}: {
  searchParams: Promise<{ connected?: string | string[] }>;
}) {
  return (
    <SettingsPage title="AI 연결">
      <Suspense fallback={<ProfileSkeleton rows={[2]} />}>
        <Connect searchParams={searchParams} />
      </Suspense>
    </SettingsPage>
  );
}
