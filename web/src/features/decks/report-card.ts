"use server";

import { requestTimeoutMs } from "@/supabase/failure";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";
import type { Block } from "./authoring";
import { isReportReason } from "./report-reason";

const failed = "지금은 처리할 수 없어요. 잠시 후 다시 시도해 주세요.";
const rejected = "요청이 거절됐어요. 설정에서 다시 로그인한 뒤 시도해 주세요.";

/**
 * Reports a card a model made, sending its 칸 as they would be stored, with no back beside them:
 * the card need not be saved anywhere. Answers what to say of how it went.
 */
export async function reportCard(reason: string, blocks: Block[]): Promise<string> {
  if (!isReportReason(reason) || !Array.isArray(blocks)) return failed;
  const client = await createClient();
  const user = await readUserId(client);
  if ("failure" in user) return user.failure === "rejected" ? rejected : failed;
  const { error } = await client
    .from("card_reports")
    .insert({ reason, front: blocks, back: [] })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (!error) return "신고했어요. 검토할게요.";
  console.error(`reportCard: ${error.code}`);
  return error.code === "42501" ? rejected : failed;
}
