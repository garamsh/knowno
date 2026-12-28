"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef } from "react";

import { answerSavedAt, subscribeAnswerSaved } from "../answer-saved";
import { studyDayEnd, studyDayStart } from "../queue";

/** How long a page read again for a new study day waits before it is read for that day once more. */
const readAgainAfterMs = 60_000;

/**
 * Reads the page it is on again, once, when a study answer the server stored after [readAt], the
 * server's time when the page read its data, has landed: on showing, for one that landed while
 * the page was away, and while shown, for one still in flight (ADR 0169). It also reads the page
 * again once the study day it was read in is over, whether it was shown then or is seen after it. It
 * draws nothing.
 */
export function StudyFreshness({ readAt }: { readAt: number }) {
  const router = useRouter();
  /** The latest saved answer this page has already been read again for. */
  const readAgainFor = useRef<number | null>(null);
  useEffect(() => {
    const readAgainIfStale = () => {
      const saved = answerSavedAt();
      if (saved === null || saved <= readAt) return;
      if (readAgainFor.current !== null && saved <= readAgainFor.current) return;
      readAgainFor.current = saved;
      router.refresh();
    };
    readAgainIfStale();
    return subscribeAnswerSaved(readAgainIfStale);
  }, [readAt, router]);

  /** The end of the study day this page was last read again for. */
  const readAgainForDay = useRef<number | null>(null);
  useEffect(() => {
    const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;
    const end = studyDayEnd(studyDayStart(readAt, zone), zone);
    const readAgainIfOver = () => {
      if (document.visibilityState === "hidden" || Date.now() < end) return;
      readAgainForDay.current = end;
      router.refresh();
    };
    // A browser's clock ahead of the server's is told the day before again, and must not ask at once.
    const wait = readAgainForDay.current === end ? readAgainAfterMs : 0;
    const timer = setTimeout(readAgainIfOver, Math.max(end - Date.now(), wait));
    // A timer may not have run while the page was away.
    document.addEventListener("visibilitychange", readAgainIfOver);
    return () => {
      clearTimeout(timer);
      document.removeEventListener("visibilitychange", readAgainIfOver);
    };
  }, [readAt, router]);
  return null;
}
