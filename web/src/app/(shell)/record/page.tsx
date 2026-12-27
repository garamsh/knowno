import type { Metadata } from "next";
import { Suspense } from "react";

import { ScreenSkeleton } from "@/design/screen-skeleton";
import { StudyStateRead } from "@/features/study";

import { RecordContent } from "./_components/record";
import { RecordSkeleton } from "./_components/record-skeleton";

export const metadata: Metadata = { title: "분석 · 알아몰라" };

/**
 * 분석: what is often missed, what is remembered, what is ahead and the study days. The address
 * stays `/record`, so old links hold.
 */
export default function RecordPage() {
  return (
    <ScreenSkeleton title="분석" topLevel>
      <Suspense fallback={<RecordSkeleton />}>
        <StudyStateRead>
          <RecordContent />
        </StudyStateRead>
      </Suspense>
    </ScreenSkeleton>
  );
}
