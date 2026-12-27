"use client";

import { usePathname } from "next/navigation";
import { useEffect, useEffectEvent, useRef, useState } from "react";

import { readSignedInUser } from "../actions";

/** Where signing out leads, and what a visitor with no session is shown. */
const signInPath = "/login";

/** Whose an import is, for what sends its photos and its cards. */
export type ImportOwner = {
  /** The user the import is of; null until one is known. */
  id: () => string | null;
  /**
   * Makes the import the signed-in user's as its photos are picked or about to be sent, unless it is one's
   * already, and answers whose it is; null where that cannot be told, and nothing may be sent.
   */
  claim: () => Promise<string | null>;
  /** Ends the import, a request of it having been refused as another user's. */
  end: () => void;
};

/**
 * Keeps an import to the user who started it: it [end]s once this browser is signed out or signed
 * in as another, which is asked as its photos are picked, on every page the user goes to and
 * each time the tab is seen again. Only `claim`, which the user's own choice to pick or to send leads to,
 * makes it anyone's: a user found signed in later is not taken for the one who started it. [first]
 * is whose it is already, from the screen before. The import is
 * `hidden` on the sign-in page and after it, until the user is known to be the same; `confirm` asks
 * at once and says whether the import may go on.
 */
export function useImportOwner(
  end: () => void,
  first: string | null = null,
): ImportOwner & {
  hidden: boolean;
  confirm: () => Promise<boolean>;
} {
  const path = usePathname();
  const owner = useRef(first);
  const gone = useRef(false);
  const [known, setKnown] = useState(true);
  if (path === signInPath && known) setKnown(false);

  /** The signed-in user, once the import may go on for them; null where nobody could say. */
  async function ask(): Promise<{ user: string | null } | "ended"> {
    const user = await readSignedInUser().catch(() => ({ failure: "unreachable" as const }));
    if (gone.current) return "ended";
    if ("failure" in user) {
      if (user.failure === "unreachable") return { user: null };
      end();
      return "ended";
    }
    // After the sign-in page an import that is nobody's yet could be anyone's.
    if (owner.current === null ? !known : owner.current !== user.userId) {
      end();
      return "ended";
    }
    setKnown(true);
    return { user: user.userId };
  }
  async function confirm(): Promise<boolean> {
    return (await ask()) !== "ended";
  }
  async function claim(): Promise<string | null> {
    if (owner.current === null) {
      const asked = await ask();
      if (asked !== "ended") owner.current ??= asked.user;
    }
    return owner.current;
  }
  const check = useEffectEvent(() => {
    void confirm();
  });
  useEffect(() => {
    gone.current = false;
    return () => {
      gone.current = true;
    };
  }, []);
  // The first page is the one the import starts on, which `claim` asks for.
  const from = useRef(path);
  useEffect(() => {
    if (from.current === path) return;
    from.current = "";
    check();
  }, [path]);
  useEffect(() => {
    const seen = () => {
      if (document.visibilityState === "visible") check();
    };
    document.addEventListener("visibilitychange", seen);
    return () => {
      document.removeEventListener("visibilitychange", seen);
    };
  }, []);
  return { hidden: !known, confirm, claim, id: () => owner.current, end };
}
