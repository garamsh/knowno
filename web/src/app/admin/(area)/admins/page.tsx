import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { AdminsContent } from "../_components/content";

/** 관리자: the admins, with granting and revoking (ADR 0181). */
export default function Page() {
  return (
    <>
      <PageHeader title="관리자" />
      <PageBody>
        <Suspense fallback={<AdminSkeleton />}>
          <AdminsContent />
        </Suspense>
      </PageBody>
    </>
  );
}
