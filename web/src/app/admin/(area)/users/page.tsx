import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { UsersContent } from "../_components/content";

/** The header while the page is read; the read page draws its own. */
const fallback = (
  <>
    <PageHeader title="사용자" />
    <PageBody>
      <AdminSkeleton />
    </PageBody>
  </>
);

/** Every user as a paged table, with the one chosen beside it (ADR 0181). */
export default function Page({ searchParams }: PageProps<"/admin/users">) {
  return (
    <Suspense fallback={fallback}>
      <UsersContent searchParams={searchParams} />
    </Suspense>
  );
}
