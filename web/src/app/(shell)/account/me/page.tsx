import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";

import { ProfileSkeleton } from "../_components/profile-skeleton";
import { Me } from "./me";

export const metadata: Metadata = { title: "계정 · 알아몰라" };

export default function MePage() {
  return (
    <SettingsPage title="계정">
      <Suspense fallback={<ProfileSkeleton rows={[1, 2]} />}>
        <Me />
      </Suspense>
    </SettingsPage>
  );
}
