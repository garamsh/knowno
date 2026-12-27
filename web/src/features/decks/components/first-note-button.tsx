"use client";

import { useState } from "react";

import { buttonClass } from "@/design/button";

import { NewNote } from "./new-note";

/** 홈's one action with no note yet, as the phone's: "새 노트 만들기", which opens 새 노트. */
export function FirstNoteButton() {
  const [open, setOpen] = useState(false);
  return (
    <>
      <button
        type="button"
        onClick={() => {
          setOpen(true);
        }}
        className={`${buttonClass("primary", "cta")} w-full`}
      >
        새 노트 만들기
      </button>
      {open && (
        <NewNote
          close={() => {
            setOpen(false);
          }}
        />
      )}
    </>
  );
}
