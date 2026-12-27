"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef } from "react";

/** The width from which a side panel stands beside its page rather than over it. */
const beside = "(min-width: 96rem)";

/**
 * Makes everything on the page but [panel] and its scrim inert, so neither the keyboard nor a
 * screen reader reaches what the panel lies over; returns what lets it go.
 */
function holdBehind(panel: Element): () => void {
  const held: Element[] = [];
  for (let node: Element = panel; node !== document.body && node.parentElement;) {
    for (const other of node.parentElement.children) {
      if (other === node || other.hasAttribute("inert") || other.hasAttribute("data-scrim")) {
        continue;
      }
      other.setAttribute("inert", "");
      held.push(other);
    }
    node = node.parentElement;
  }
  return () => {
    for (const element of held) element.removeAttribute("inert");
  };
}

/**
 * Inside a side panel: where the panel lies over the page, the page under it is inert and focus
 * moves into the panel; closed, focus returns to what opened it. Escape opens [href], which
 * closes it, a sheet open over the panel taking the Escape first.
 */
export function CloseOnEscape({ href }: { href: string }) {
  const router = useRouter();
  const ref = useRef<HTMLSpanElement>(null);
  useEffect(() => {
    const panel = ref.current?.parentElement;
    if (!panel) return;
    const opener = document.activeElement;
    // A test's document has no matchMedia, and is read as narrow.
    const wide = typeof window.matchMedia === "function" ? window.matchMedia(beside) : null;
    let release: (() => void) | null = null;
    const place = () => {
      release?.();
      release = wide?.matches ? null : holdBehind(panel);
      if (release && !panel.contains(document.activeElement)) panel.focus();
    };
    place();
    wide?.addEventListener("change", place);
    return () => {
      wide?.removeEventListener("change", place);
      release?.();
      // Only where closing left focus nowhere: a link pressed elsewhere keeps it.
      const lost = document.activeElement === null || document.activeElement === document.body;
      if ((lost || panel.contains(document.activeElement)) && opener instanceof HTMLElement) {
        if (opener.isConnected) opener.focus();
      }
    };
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
