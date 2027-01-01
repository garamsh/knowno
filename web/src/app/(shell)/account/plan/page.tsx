import type { Metadata } from "next";
import { Suspense } from "react";

import { SettingsPage } from "@/design/settings-list";

import { ProfileSkeleton } from "../_components/profile-skeleton";
import { Plan } from "./plan";

export const metadata: Metadata = { title: "내 플랜 · 알아몰라" };

export default function PlanPage() {
  return (
    <SettingsPage title="내 플랜">
      <Suspense fallback={<ProfileSkeleton rows={[2]} />}>
        <Plan />
      </Suspense>
    </SettingsPage>
  );
}
