import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { LogContent } from "../_components/content";

/** 작업 기록: the latest admin writes (ADR 0281). */
export default function Page() {
  return (
    <>
      <PageHeader title="작업 기록" note="최근 100건" />
      <PageBody>
        <Suspense fallback={<AdminSkeleton />}>
          <LogContent />
        </Suspense>
      </PageBody>
    </>
  );
}
