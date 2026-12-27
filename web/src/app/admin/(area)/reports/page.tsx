import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { NotesContent } from "../_components/content";

/** 신고: the reported and held notes, what the triage did and its switches (ADR 0281). */
export default function Page({ searchParams }: PageProps<"/admin/reports">) {
  return (
    <>
      <PageHeader title="신고" />
      <Suspense
        fallback={
          <PageBody>
            <AdminSkeleton />
          </PageBody>
        }
      >
        <NotesContent section="reports" searchParams={searchParams} />
      </Suspense>
    </>
  );
}
