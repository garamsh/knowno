import { markAnswerSaved } from "./answer-saved";
import type { AnswerWrite, WriteResult } from "./answer-write";
import { recordAnswer } from "./record-answer";

/**
 * Writes one answer or toggle on the server. A saved write is recorded for the pages that show
 * study state.
 */
export async function saveAnswer(write: AnswerWrite): Promise<WriteResult> {
  const recorded = await recordAnswer(write);
  if (recorded.saved) markAnswerSaved(recorded.savedAt);
  return recorded;
}
