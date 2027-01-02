import { readDeckList } from "@/features/decks";
import {
  type DayProgress,
  readDayProgress,
  readExamToday,
  readToday,
  readyServerEngine,
  type StudyTime,
} from "@/features/study";
import { saveStudyTimeChoice } from "@/features/study/actions";

import { readExamSetup } from "./read-exam-setup";

/**
 * What 하루 학습 시간's ways in are drawn from, for the day [progress] counted at [readAt] in
 * [timeZone]: null while it is not open to the account, and where its sheet cannot be drawn.
 */
export async function studyTimeOf(
  progress: DayProgress,
  { readAt, timeZone }: { readAt: number; timeZone: string },
): Promise<StudyTime | null> {
  const { studyMinutes, time, finished } = progress;
  if (studyMinutes === null) return null;
  const exam = await readExamSetup({ readAt, timeZone });
  if (!exam) return null;
  return {
    minutes: studyMinutes,
    started: finished > 0,
    basis: time?.basis ?? null,
    exam,
    save: saveStudyTimeChoice,
  };
}

/**
 * [studyTimeOf] today, for a page that counts the day for this alone: null with no note, as the
 * phone shows no study time in 설정 then.
 */
export async function readStudyTime(): Promise<StudyTime | null> {
  const [read, today] = await Promise.all([readDeckList(), readToday()]);
  if ("failure" in read || "failure" in today || read.library.decks.length === 0) return null;
  if ("failure" in (await readyServerEngine())) return null;
  const exam = await readExamToday(today.today);
  return studyTimeOf(readDayProgress(today.today, read.library.cards, exam), today.today);
}
