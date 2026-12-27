import { Suspense } from "react";

import { PageBody, PageHeader } from "@/features/admin";

import { AdminSkeleton } from "../_components/admin-skeleton";
import { NotesContent } from "../_components/content";

/** 공개 노트: the public and hidden notes, searched by name or owner, and the banned words (ADR 0281). */
export default function Page({ searchParams }: PageProps<"/admin/decks">) {
  return (
    <>
      <PageHeader title="공개 노트" />
      <Suspense
        fallback={
          <PageBody>
            <AdminSkeleton />
          </PageBody>
        }
      >
        <NotesContent section="decks" searchParams={searchParams} />
      </Suspense>
    </>
  );
}
