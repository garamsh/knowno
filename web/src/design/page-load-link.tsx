import type { AnchorHTMLAttributes } from "react";

/**
 * A link that loads its page anew instead of moving in the client router, for a move to or from the
 * page a visitor with no session sees at `/`: the router would keep that page as `/` and show it
 * again after sign-in, and only a page load opens it (ADR 0307).
 */
export function PageLoadLink(props: AnchorHTMLAttributes<HTMLAnchorElement> & { href: string }) {
  return <a {...props} />;
}
