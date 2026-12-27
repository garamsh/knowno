"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef } from "react";

/** The width from which a side panel stands beside its page rather than over it. */
const beside = "(min-width: 96rem)";

/**
 * Inside a side panel: where the panel lies over the page, focus moves into it, and Escape opens
 * [href], which leaves it. A sheet open over the panel takes the Escape first.
 */
export function CloseOnEscape({ href }: { href: string }) {
  const router = useRouter();
  const ref = useRef<HTMLSpanElement>(null);
  useEffect(() => {
    // A test's document has no matchMedia, and is read as narrow.
    const wide = typeof window.matchMedia === "function" && window.matchMedia(beside).matches;
    if (!wide) ref.current?.parentElement?.focus();
  }, []);
  useEffect(() => {
    const close = (event: KeyboardEvent) => {
      if (event.key === "Escape" && !event.defaultPrevented) router.push(href);
    };
    document.addEventListener("keydown", close);
    return () => {
      document.removeEventListener("keydown", close);
    };
  }, [href, router]);
  return <span ref={ref} hidden />;
}
