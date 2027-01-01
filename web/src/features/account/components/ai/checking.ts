"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef, useState } from "react";

import { type Connection, isChatGpt, isClaude, readConnections, useConnections } from "./grants";
import { words } from "./words";

/**
 * Reads the connections again when the user is back from [ai], and once its grant, or one not
 * there when it was opened, is listed, goes to the list saying so.
 */
export function useChecking(ai: "Claude" | "ChatGPT", say: (words: string) => void) {
  const { connections, reload } = useConnections();
  const router = useRouter();
  /** What was connected before the AI was opened, null where the list could not be read then. */
  const before = useRef<Promise<Connection[] | null>>(null);
  const [opened, setOpened] = useState(false);
  const [missed, setMissed] = useState(false);

  const check = async (asked: boolean) => {
    const now = await reload();
    if (now === null) {
      setMissed(false);
      say(words.listFailed);
      return;
    }
    const known = await before.current;
    const its = ai === "Claude" ? isClaude : isChatGpt;
    // One that was there before counts only once it is granted again: removed in the AI alone, it
    // stays in the list. With nothing to compare, the name alone counts.
    const fresh = (one: Connection) => {
      if (!known) return its(one);
      const old = known.find(({ clientId }) => clientId === one.clientId);
      return !old || Date.parse(one.grantedAt) > Date.parse(old.grantedAt);
    };
    if (now.some(fresh)) {
      router.replace(`/account/connect?connected=${ai.toLowerCase()}`);
    } else if (asked) {
      setMissed(true);
    }
  };
  const latest = useRef(check);
  useEffect(() => {
    latest.current = check;
  });
  useEffect(() => {
    if (!opened) return;
    const back = () => {
      if (document.visibilityState === "visible") void latest.current(false);
    };
    document.addEventListener("visibilitychange", back);
    window.addEventListener("focus", back);
    return () => {
      document.removeEventListener("visibilitychange", back);
      window.removeEventListener("focus", back);
    };
  }, [opened]);

  return {
    opened,
    missed,
    /** Notes what is connected as the AI is opened. */
    open: () => {
      before.current ??= connections ? Promise.resolve(connections) : readConnections();
      setOpened(true);
      setMissed(false);
    },
    check: () => void check(true),
  };
}
