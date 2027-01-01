"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef, useState } from "react";

import { isChatGpt, isClaude, useConnections } from "./grants";
import { words } from "./words";

/**
 * Reads the connections again when the user is back from [ai], and once its grant, or one not
 * there when it was opened, is listed, goes to the list saying so. Where its grant is listed
 * before it is opened, the page goes to the list.
 */
export function useChecking(ai: "Claude" | "ChatGPT", say: (words: string) => void) {
  const { connections, reload } = useConnections();
  const router = useRouter();
  const its = ai === "Claude" ? isClaude : isChatGpt;
  /** The clients connected when the AI was opened, null where the list was not read by then. */
  const before = useRef<ReadonlySet<string> | null>(null);
  const [opened, setOpened] = useState(false);
  const [missed, setMissed] = useState(false);

  // A page opened by its address: there is nothing left to connect.
  const connected = !opened && (connections?.some(its) ?? false);
  useEffect(() => {
    if (connected) router.replace("/account/connect");
  }, [connected, router]);

  const check = async (asked: boolean) => {
    const now = await reload();
    if (now === null) {
      setMissed(false);
      say(words.listFailed);
      return;
    }
    const known = before.current;
    const added = known === null ? [] : now.filter((one) => !known.has(one.clientId));
    const made = added.find(its) ?? now.find(its) ?? added[0];
    if (made) {
      const query = new URLSearchParams({ connected: ai.toLowerCase(), client: made.clientId });
      router.replace(`/account/connect?${query}`);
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
      if (connections) before.current ??= new Set(connections.map(({ clientId }) => clientId));
      setOpened(true);
      setMissed(false);
    },
    check: () => void check(true),
  };
}
