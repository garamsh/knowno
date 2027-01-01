"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef, useState } from "react";

import { isChatGpt, isClaude, useConnections } from "./grants";
import { words } from "./words";

/**
 * Reads the connections again when the user is back from [ai], and once its grant, or one not
 * there when it was opened, is listed, goes to the list saying so.
 */
export function useChecking(ai: "Claude" | "ChatGPT", say: (words: string) => void) {
  const { connections, reload } = useConnections();
  const router = useRouter();
  /** The clients connected before the AI was opened, or null until it is. */
  const before = useRef<ReadonlySet<string> | null>(null);
  const [opened, setOpened] = useState(false);
  const [missed, setMissed] = useState(false);

  const check = async (asked: boolean) => {
    const now = await reload();
    if (now === null) {
      setMissed(false);
      say(words.listFailed);
      return;
    }
    const known = before.current;
    const its = ai === "Claude" ? isClaude : isChatGpt;
    if (now.some((one) => its(one) || (known !== null && !known.has(one.clientId)))) {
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
      if (connections) before.current ??= new Set(connections.map((one) => one.clientId));
      setOpened(true);
      setMissed(false);
    },
    check: () => void check(true),
  };
}
