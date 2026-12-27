import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { PlansContent } from "../_components/content";

/** 요금제: each plan's terms, AI configuration and users, and its versions (ADR 0181). */
export default function Page({ searchParams }: PageProps<"/admin/plans">) {
  return (
    <>
      <PageHeader title="요금제" />
      <PageBody>
        <Suspense fallback={<AdminSkeleton />}>
          <PlansContent searchParams={searchParams} />
        </Suspense>
      </PageBody>
    </>
  );
}
