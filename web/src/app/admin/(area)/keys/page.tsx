import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { KeysContent } from "../_components/content";

/** 키와 비밀값: the AI providers' keys and the store's secrets (ADR 0281). */
export default function Page({ searchParams }: PageProps<"/admin/keys">) {
  return (
    <>
      <PageHeader title="키와 비밀값" />
      <PageBody>
        <Suspense fallback={<AdminSkeleton />}>
          <KeysContent searchParams={searchParams} />
        </Suspense>
      </PageBody>
    </>
  );
}
