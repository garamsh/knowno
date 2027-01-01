import { AiConnections, mcpLocked, readMyPlan } from "@/features/account";
import { readDeckList } from "@/features/decks";

const connected = { claude: "Claude", chatgpt: "ChatGPT" } as const;

/** AI 연결 as the plan read and the user's notes make it. */
export async function Connect({
  searchParams,
}: {
  searchParams: Promise<{ connected?: string | string[] }>;
}) {
  const [{ connected: which }, plan, read] = await Promise.all([
    searchParams,
    readMyPlan(),
    readDeckList(),
  ]);
  return (
    <AiConnections
      locked={mcpLocked(plan)}
      noteNames={"failure" in read ? [] : read.library.decks.map((deck) => deck.name)}
      fresh={which === "claude" || which === "chatgpt" ? connected[which] : undefined}
    />
  );
}
