import { mcpLocked, readMyPlan } from "@/features/account";

import { AiConnection } from "../_components/ai-connection";

/** AI 연결, locked where the plan read says 무료. */
export async function Connect() {
  return <AiConnection locked={mcpLocked(await readMyPlan())} />;
}
