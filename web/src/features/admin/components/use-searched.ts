"use client";

import { useEffect, useState } from "react";

/**
 * What [search] finds for [query] among what [params] narrow to, or null while nothing is searched
 * and until the first answer; `"failed"` when the call did not come back. It is asked again when
 * [query] or [params] change, and when [version] does, which the server changes each time it draws
 * the page, so that a write under a search shows. The last answer stands while the next is read.
 */
export function useSearched<Found>(
  query: string,
  params: Record<string, string>,
  version: number,
  search: (query: string, params: Record<string, string>) => Promise<Found>,
): Found | "failed" | null {
  const [found, setFound] = useState<Found | "failed" | null>(null);
  const asked = JSON.stringify(params);
  useEffect(() => {
    if (query === "") return;
    // An answer to an older ask that arrives late is dropped.
    let stale = false;
    search(query, JSON.parse(asked) as Record<string, string>).then(
      (answer) => {
        if (!stale) setFound(() => answer);
      },
      () => {
        if (!stale) setFound("failed");
      },
    );
    return () => {
      stale = true;
    };
  }, [query, asked, version, search]);
  return query === "" ? null : found;
}
