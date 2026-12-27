import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "./_components/admin-skeleton";
import { OverviewContent } from "./_components/content";

/** The header while the page is read; the read page draws its own. */
const fallback = (
  <>
    <PageHeader title="개요" />
    <PageBody>
      <AdminSkeleton />
    </PageBody>
  </>
);

/** 개요: a span's figures against the span before, what waits on an operator and the newest log entries (ADR 0155, ADR 0281). */
export default function Page({ searchParams }: PageProps<"/admin">) {
  return (
    <Suspense fallback={fallback}>
      <OverviewContent searchParams={searchParams} />
    </Suspense>
  );
}
