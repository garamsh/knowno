import type { Metadata } from "next";
import { Suspense } from "react";

import { Profile } from "./_components/profile";
import { ProfileSkeleton } from "./_components/profile-skeleton";

export const metadata: Metadata = { title: "설정 · 알아몰라" };

/** 설정, as the phone's: a few rows, each opening a page of its own (ADR 0369). */
export default function AccountPage() {
  return (
    <div data-settings className="mx-auto flex w-full max-w-list flex-1 flex-col gap-5">
      <h1 className="text-settings-title">설정</h1>
      <Suspense fallback={<ProfileSkeleton account />}>
        <Profile />
      </Suspense>
    </div>
  );
}
