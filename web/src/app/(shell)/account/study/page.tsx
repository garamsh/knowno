import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";

import { ProfileSkeleton } from "../_components/profile-skeleton";
import { Study } from "./study";

export const metadata: Metadata = { title: "학습 · 알아몰라" };

export default function StudyPage() {
  return (
    <SettingsPage title="학습">
      <Suspense fallback={<ProfileSkeleton rows={[1]} />}>
        <Study />
      </Suspense>
    </SettingsPage>
  );
}
