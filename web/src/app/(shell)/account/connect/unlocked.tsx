import { redirect } from "next/navigation";
import type { ReactNode } from "react";

import { mcpLocked, readMyPlan } from "@/features/account";

/** [children] where AI 연결 is open to the user; the choice of an AI, which says why, where not. */
export async function Unlocked({ children }: { children: ReactNode }) {
  if (mcpLocked(await readMyPlan())) redirect("/account/connect");
  return children;
}
