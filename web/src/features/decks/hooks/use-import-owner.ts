"use client";

import { usePathname } from "next/navigation";
import { useEffect, useEffectEvent, useRef, useState } from "react";

import { readSignedInUser } from "../actions";

/** Where signing out leads, and what a visitor with no session is shown. */
const signInPath = "/login";

/**
 * Keeps an import to the user who started it: it [end]s once this browser is signed out or signed
 * in as another, which is asked as the import starts, on every page the user goes to and each time
 * the tab is seen again. The import is `hidden` on the sign-in page and after it, until the user is
 * known to be the same; `confirm` asks at once and says whether the import may go on.
 */
export function useImportOwner(end: () => void): {
  hidden: boolean;
  confirm: () => Promise<boolean>;
} {
  const path = usePathname();
  const owner = useRef<string | null>(null);
  const gone = useRef(false);
  const [known, setKnown] = useState(true);
  if (path === signInPath && known) setKnown(false);

  async function confirm(): Promise<boolean> {
    const user = await readSignedInUser().catch(() => ({ failure: "unreachable" as const }));
    if (gone.current) return false;
    if ("failure" in user) {
      if (user.failure === "unreachable") return true;
      end();
      return false;
    }
    if (owner.current !== null && owner.current !== user.userId) {
      end();
      return false;
    }
    owner.current = user.userId;
    setKnown(true);
    return true;
  }
  const ask = useEffectEvent(() => {
    void confirm();
  });
  useEffect(() => {
    gone.current = false;
    return () => {
      gone.current = true;
    };
  }, []);
  useEffect(() => {
    ask();
  }, [path]);
  useEffect(() => {
    const seen = () => {
      if (document.visibilityState === "visible") ask();
    };
    document.addEventListener("visibilitychange", seen);
    return () => {
      document.removeEventListener("visibilitychange", seen);
    };
  }, []);
  return { hidden: !known, confirm };
}
