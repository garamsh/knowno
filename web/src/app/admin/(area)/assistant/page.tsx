import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { AssistantContent } from "../_components/content";

/** 말랑이: each plan's assistant configuration and daily token budget, the chosen plan's draft and the prompt versions. */
export default function Page({ searchParams }: PageProps<"/admin/assistant">) {
  return (
    <>
      <PageHeader title="말랑이" />
      <PageBody>
        <Suspense fallback={<AdminSkeleton />}>
          <AssistantContent searchParams={searchParams} />
        </Suspense>
      </PageBody>
    </>
  );
}
