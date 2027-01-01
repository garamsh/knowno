"use client";

import { useState } from "react";

import type { DeckId } from "@/features/decks";
import { useFragmentArrival } from "@/design/use-address";

import { ExamPlus } from "./exam-plus";
import { ExamSheet } from "./exam-sheet";
import type { ExamSetup } from "./exam-types";

/** The sheet, or for an account without 플러스 what it is shown instead. */
export function ExamOpen(props: { setup: ExamSetup; adding?: DeckId; close: () => void }) {
  return props.setup.plus ? <ExamSheet {...props} /> : <ExamPlus close={props.close} />;
}

/** A note page's "시험 모드", which its menu asks for by `#exam`: the sheet with that note chosen. */
export function ExamOnArrival({ setup, deckId }: { setup: ExamSetup; deckId: DeckId }) {
  const [open, setOpen] = useState(false);
  useFragmentArrival("exam", () => {
    setOpen(true);
  });
  return (
    open && (
      <ExamOpen
        setup={setup}
        adding={deckId}
        close={() => {
          setOpen(false);
        }}
      />
    )
  );
}
