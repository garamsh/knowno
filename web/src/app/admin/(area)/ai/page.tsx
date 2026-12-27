import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { AiContent } from "../_components/content";

/** The header while the page is read; the read page draws its own. */
const fallback = (
  <>
    <PageHeader title="사진 읽기" />
    <PageBody>
      <AdminSkeleton />
    </PageBody>
  </>
);

/** 사진 읽기: each plan's configuration, the chosen plan's draft, the results and the prompt versions. */
export default function Page({ searchParams }: PageProps<"/admin/ai">) {
  return (
    <Suspense fallback={fallback}>
      <AiContent searchParams={searchParams} />
    </Suspense>
  );
}
