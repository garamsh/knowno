"use client";

import { useRouter } from "next/navigation";
import { type MouseEvent, useEffect, useRef, useState } from "react";

import { leaveThen } from "@/design/use-back-entry";

import type { WriteQueue } from "../write-queue";

/** Where a leave goes: a link's address, or the entry before this page, as the browser's back. */
type Destination = { href: string } | "previous";

/**
 * Leaving the study page while [writes] holds answers not saved: [exit] sends them before a link
 * out is followed, [exitDialog] before a dialog's choice leaves and [exitBack] before the
 * browser's back does, and [leaving] holds where it was going while the screen asks, which [stay]
 * answers by staying and [go] by going. [holdsBack] is set from the first answer [unsaved] until
 * the page is left, while the screen holds the history entry that brings the back to [exitBack].
 * While [unsaved], unloading the page asks the browser first.
 */
export function useLeave(writes: WriteQueue, unsaved: boolean) {
  const router = useRouter();
  /** Where a leave held back by unsaved answers was going, while the screen asks; else null. */
  const [leaving, setLeaving] = useState<Destination | null>(null);
  // Kept once every answer is saved, so that no answer pushes and drops an entry of its own.
  const [holdsBack, setHoldsBack] = useState(false);
  if (unsaved && !holdsBack) setHoldsBack(true);
  /** The control that asked to leave, which takes the focus back if the user stays. */
  const leaveFrom = useRef<HTMLElement | null>(null);
  /** Whether a dialog's leave is sending the answers or going, so a second one does nothing. */
  const exiting = useRef(false);
  /** Goes to [to] once the history entries held over this page are dropped. */
  function go(to: Destination) {
    leaveThen(() => {
      if (to !== "previous") {
        router.push(to.href);
        return;
      }
      // Where nothing comes before this page the back stays on it, and the next answer holds an
      // entry again.
      if (writes.getStatus().pending === 0) setHoldsBack(false);
      window.history.back();
    });
  }
  /**
   * A link out of the page while answers wait to be saved or an entry is held: instead of
   * following it, sends them, the failed one again first, then goes to [href], or asks before
   * leaving if one fails again. With none waiting, a click that opens another tab is left to the
   * browser.
   */
  function exit(event: MouseEvent<HTMLAnchorElement>, href: string) {
    if (writes.getStatus().pending === 0) {
      const elsewhere = event.ctrlKey || event.metaKey || event.shiftKey || event.altKey;
      if (!holdsBack || elsewhere) return;
    }
    event.preventDefault();
    leaveFrom.current = event.currentTarget;
    void writes.flush().then((saved) => {
      if (saved) go({ href });
      else setLeaving({ href });
    });
  }
  /**
   * Sends the answers waiting, the failed one again first, then goes to [to], or asks before
   * leaving if one fails again. A second call while one is sending or going does nothing.
   */
  function sendThenGo(to: Destination) {
    if (exiting.current) return;
    exiting.current = true;
    void writes.flush().then((saved) => {
      // The page a back leaves is kept, and a later back reaches it again.
      if (!saved || to === "previous") exiting.current = false;
      if (saved) go(to);
      else setLeaving(to);
    });
  }
  /** Leaves for [href] from an open dialog. */
  function exitDialog(href: string) {
    // The dialog's own close returns the focus if the user stays.
    leaveFrom.current = null;
    sendThenGo({ href });
  }
  /** Leaves as the browser's back does. */
  function exitBack() {
    leaveFrom.current = null;
    sendThenGo("previous");
  }
  function stay() {
    setLeaving(null);
    leaveFrom.current?.focus();
  }
  // A page left is kept hidden, and holds no entry when it is shown again with every answer saved.
  useEffect(
    () => () => {
      setHoldsBack(false);
    },
    [],
  );
  // Unloading the page drops the writes still waiting, so the browser asks first; the page's own
  // links out go through [exit].
  useEffect(() => {
    if (!unsaved) return;
    const listener = (event: BeforeUnloadEvent) => {
      event.preventDefault();
    };
    window.addEventListener("beforeunload", listener);
    return () => {
      window.removeEventListener("beforeunload", listener);
    };
  }, [unsaved]);
  return { leaving, holdsBack, exit, exitDialog, exitBack, stay, go };
}
