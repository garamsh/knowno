"use client";

import { useId } from "react";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { CardMeadow } from "@/design/card-meadow";
import { PlusLink } from "@/design/plus-link";
import { useModalDialog } from "@/design/sheet";

import { words } from "./words";

/**
 * The card on which the mascot says that AI 연결 takes 플러스, as the phone's `showMascotDialog`.
 * Nothing is sold on the web: its action opens 내 플랜, which says where 플러스 is bought.
 */
export function PlusDialog({ close }: { close: () => void }) {
  const dialog = useModalDialog(close);
  const title = useId();
  return (
    <dialog
      {...dialog}
      aria-labelledby={title}
      onClick={(event) => {
        if (event.target === event.currentTarget) close();
      }}
      className="fixed inset-0 m-auto max-h-[var(--visible-height,100dvh)] w-[calc(100%-3.5rem)] max-w-83.5 overflow-x-hidden overflow-y-auto rounded-sheet bg-surface p-0 text-center break-keep text-ink backdrop:bg-scrim"
    >
      <div className="flex flex-col gap-2 px-5 pt-7 pb-5">
        <h2 id={title} className="text-headline">
          {words.plusTitle}
        </h2>
        <p className="text-body text-muted">{words.plusLine}</p>
      </div>
      {/* Where the screen is short there is no mascot, and the crest keeps under the words. */}
      <div className="[@media(max-height:32rem)]:pt-5">
        <CardMeadow
          mascot={
            <Mascot
              expression="happy"
              still
              className="block size-28 [@media(max-height:32rem)]:hidden"
            />
          }
        >
          <div className="flex flex-col gap-1 px-5 pt-11 pb-3">
            <PlusLink close={close} className={`${buttonClass("primary", "cta")} w-full`} />
            <button
              type="button"
              onClick={close}
              className={`${buttonClass("text", "header")} w-full`}
            >
              {words.close}
            </button>
          </div>
        </CardMeadow>
      </div>
    </dialog>
  );
}
