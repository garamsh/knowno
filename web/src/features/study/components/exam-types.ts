/** A note as the exam sheet lists it. */
export type ExamNote = { id: string; name: string; cards: number };

/** The saved exam while it is on: its date, as `YYYY-MM-DD`, and its notes. */
export type SavedExam = { date: string; deckIds: string[] };

/** What the days until the exam ask for, as rules for the chosen date and notes come out. */
export type ExamPlan = {
  daysLeft: number;
  perDay: number;
  minutes: number;
  covers: number;
  total: number;
  perDayForAll: number;
  shortOfTime: boolean;
};

export type ExamWrite = { saved: true } | { saved: false; message: string };

/** What the exam row and sheet are drawn from, and what they call. */
export type ExamSetup = {
  /** Whether the account may turn it on: 플러스 or above. */
  plus: boolean;
  /** Today's study date, `YYYY-MM-DD`. */
  today: string;
  notes: ExamNote[];
  /** The exam that is on; null while none is. */
  exam: SavedExam | null;
  preview: (date: string, deckIds: string[]) => Promise<ExamPlan | null>;
  save: (date: string, deckIds: string[]) => Promise<ExamWrite>;
  end: () => Promise<ExamWrite>;
};
