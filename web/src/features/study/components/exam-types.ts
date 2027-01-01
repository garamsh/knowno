import type { DeckId } from "@/features/decks";
import type { ServerFailure } from "@/supabase/failure";

import type { ExamPlan } from "../exam-goal";
import type { Exam } from "../read-exam";

/** A note as the exam sheet lists it. */
export type ExamNote = { id: DeckId; name: string; cards: number };

export type ExamWrite = { saved: true } | { saved: false; failure: ServerFailure };

export type ExamPreview = { plan: ExamPlan } | { failure: ServerFailure | "unreadable" };

/** What the exam button and sheet are drawn from, and what they call. */
export type ExamSetup = {
  /** Whether the account may turn it on: 플러스 or above. */
  plus: boolean;
  /** Today's study date, `YYYY-MM-DD`. */
  today: string;
  notes: ExamNote[];
  /** The exam that is on; null while none is. */
  exam: Exam | null;
  preview: (date: string, deckIds: DeckId[]) => Promise<ExamPreview>;
  save: (date: string, deckIds: DeckId[]) => Promise<ExamWrite>;
  end: () => Promise<ExamWrite>;
};
