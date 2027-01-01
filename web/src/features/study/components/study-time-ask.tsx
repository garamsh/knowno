"use client";

import { useEffect, useState, useTransition } from "react";

import { buttonClass } from "@/design/button";
import { unreachableMessage } from "@/design/read-failure";
import { Sheet } from "@/design/sheet";

import { studyMinutesWords } from "../study-minutes";
import type { ExamSetup } from "./exam-types";

/** Where this browser keeps which of the two questions each account was asked. */
export const studyTimeAskedKey = "knowno.study-time-asked";

export type AskedWay = "up" | "down";

/** What was asked, by account; nothing where it cannot be read. */
function stored(): Record<string, unknown> {
  try {
    const value: unknown = JSON.parse(window.localStorage.getItem(studyTimeAskedKey) ?? "{}");
    return typeof value === "object" && value !== null ? (value as Record<string, unknown>) : {};
  } catch {
    return {};
  }
}

const askedOf = (owner: string): unknown[] => {
  const ways = stored()[owner];
  return Array.isArray(ways) ? ways : [];
};

/** Keeps that [owner] was asked [way]; false where the browser would not keep it. */
function keepAsked(owner: string, way: AskedWay): boolean {
  try {
    window.localStorage.setItem(
      studyTimeAskedKey,
      JSON.stringify({ ...stored(), [owner]: [...askedOf(owner), way] }),
    );
    return true;
  } catch {
    return false;
  }
}

/**
 * The one-time question of a longer or a shorter day, asked of [owner] once each way in this
 * browser, and not over another dialog: "[minutes]으로 바꾸기" saves it, and anything else leaves
 * the [current] time.
 */
export function StudyTimeAsk({
  owner,
  way,
  current,
  minutes,
  cards,
  save,
}: {
  owner: string;
  way: AskedWay;
  current: number;
  /** The time offered. */
  minutes: number;
  /** About how many cards a day of it gets through. */
  cards: number;
  save: (minutes: number) => ReturnType<ExamSetup["save"]>;
}) {
  const [open, setOpen] = useState(false);
  const [problem, setProblem] = useState("");
  const [pending, start] = useTransition();

  useEffect(() => {
    // After the effects that open another dialog on arrival.
    const timer = setTimeout(() => {
      if (askedOf(owner).includes(way) || document.querySelector("dialog[open]")) return;
      // A question whose asking cannot be kept would come back on every visit.
      if (keepAsked(owner, way)) setOpen(true);
    });
    return () => {
      clearTimeout(timer);
    };
  }, [owner, way]);

  if (!open) return null;
  const close = () => {
    setOpen(false);
  };
  const time = studyMinutesWords(minutes);
  return (
    <Sheet
      title={`하루 ${time}으로 ${way === "up" ? "늘려" : "줄여"} 볼까요?`}
      description={`하루 약 ${String(cards)}장이에요`}
      busy={pending}
      quiet
      close={close}
    >
      <div className="mt-4 flex flex-col gap-2">
        {problem && (
          <p role="alert" className="text-center text-caption break-keep text-dont-know-text">
            {problem}
          </p>
        )}
        <button
          type="button"
          disabled={pending}
          onClick={() => {
            setProblem("");
            start(async () => {
              try {
                const result = await save(minutes);
                if (result.saved) close();
                else {
                  setProblem(
                    result.failure === "unreachable"
                      ? unreachableMessage
                      : "저장하지 못했어요. 다시 시도해 주세요.",
                  );
                }
              } catch {
                setProblem("저장하지 못했어요. 다시 시도해 주세요.");
              }
            });
          }}
          className={buttonClass("primary", "cta")}
        >
          {time}으로 바꾸기
        </button>
        <button
          type="button"
          disabled={pending}
          onClick={close}
          className={`${buttonClass("text", "header")} self-center`}
        >
          {studyMinutesWords(current)} 그대로
        </button>
      </div>
    </Sheet>
  );
}
