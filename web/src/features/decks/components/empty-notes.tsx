"use client";

import { useState } from "react";

import { EmptyState } from "@/design/empty-state";

import { NewNote } from "./new-note";

/** The 노트 page while there is no note, as the phone's 노트 tab: its action opens 새 노트. */
export function EmptyNotes() {
  const [making, setMaking] = useState(false);
  return (
    <>
      <EmptyState
        first
        title="첫 노트를 만들어 볼까요?"
        action={{
          label: "새 노트 만들기",
          press: () => {
            setMaking(true);
          },
        }}
      />
      {making && (
        <NewNote
          close={() => {
            setMaking(false);
          }}
        />
      )}
    </>
  );
}
