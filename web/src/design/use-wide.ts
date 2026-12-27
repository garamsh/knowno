"use client";

import { useSyncExternalStore } from "react";

const wide = "(min-width: 1024px)";

/** Whether the page is at least 1024 px wide; a document without `matchMedia` is narrow. */
export function useWide(): boolean {
  return useSyncExternalStore(
    (changed) => {
      if (typeof window.matchMedia !== "function") return () => undefined;
      const query = window.matchMedia(wide);
      query.addEventListener("change", changed);
      return () => {
        query.removeEventListener("change", changed);
      };
    },
    () => typeof window.matchMedia === "function" && window.matchMedia(wide).matches,
    () => false,
  );
}
