import { getSession } from "@/features/account";
import { SignedOutConversation } from "@/features/assistant";

/**
 * The conversation with 말랑이 this browser keeps, seen with no account signed in: forgotten where
 * signing out or deleting the account led here, and kept for the same account's return where its
 * session ended by itself. A link here opened while signed in changes nothing.
 */
export async function KeptConversation({
  searchParams,
}: Pick<PageProps<"/login">, "searchParams">) {
  const [{ signedOut, deleted }, session] = await Promise.all([searchParams, getSession()]);
  if (session.kind !== "signed-out") return null;
  return <SignedOutConversation left={signedOut === "1" || deleted === "1"} />;
}
