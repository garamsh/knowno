import { mcpLocked, readMyPlan } from "@/features/account";
import { readDeckList } from "@/features/decks";
import {
  type ExamSetup,
  readExam,
  readExamOpen,
  studyDateOf,
  studyDayStart,
} from "@/features/study";
import { endExam, previewExam, saveExam } from "@/features/study/actions";

/**
 * What 시험 모드's button and sheet are drawn from, for the study day holding [readAt] in [timeZone]:
 * null while it is not open to the account, and where the notes cannot be read.
 */
export async function readExamSetup({
  readAt,
  timeZone,
}: {
  readAt: number;
  timeZone: string;
}): Promise<ExamSetup | null> {
  if (!(await readExamOpen())) return null;
  const [read, exam, plan] = await Promise.all([readDeckList(), readExam(), readMyPlan()]);
  if ("failure" in read) return null;
  const { decks, cards } = read.library;
  // An exam whose notes are all gone is off, and one counts the notes still there.
  const chosen = exam?.deckIds.filter((id) => decks.some((deck) => deck.id === id)) ?? [];
  return {
    // The accounts 플러스 opens MCP to are the ones it opens 시험 모드 to.
    plus: !mcpLocked(plan),
    today: studyDateOf(studyDayStart(readAt, timeZone), timeZone),
    notes: decks.map((deck) => ({
      id: deck.id,
      name: deck.name,
      cards: cards.filter((card) => card.deckId === deck.id).length,
    })),
    exam: exam && chosen.length > 0 ? { ...exam, deckIds: chosen } : null,
    preview: previewExam,
    save: saveExam,
    end: endExam,
  };
}
