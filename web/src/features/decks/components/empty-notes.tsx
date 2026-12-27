"use client";

import { useState } from "react";

import { buttonClass } from "@/design/button";

import { NewNote } from "./new-note";

/** The 노트 page while there is no note, as the phone's 노트 tab: the one sentence, and the primary that opens 새 노트. */
export function EmptyNotes() {
  const [making, setMaking] = useState(false);
  return (
    <section
      aria-labelledby="empty-notes-title"
      className="flex flex-col items-center gap-4 py-6 text-center"
    >
      <h2 id="empty-notes-title" className="text-body-strong break-keep">
        첫 노트를 만들어 볼까요?
      </h2>
      <button
        type="button"
        onClick={() => {
          setMaking(true);
        }}
        className={`${buttonClass("primary", "cta")} w-full lg:w-auto`}
      >
        새 노트 만들기
      </button>
      {making && (
        <NewNote
          close={() => {
            setMaking(false);
          }}
        />
      )}
    </section>
  );
}
