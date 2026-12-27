import { getSession } from "@/features/account";
import { SignedOutConversation } from "@/features/assistant";
import { ForgetForms } from "@/features/decks";

/**
 * What this browser keeps of an account, seen with none signed in: the conversation with 말랑이 and
 * the forms remembered for its notes. They are forgotten where signing out or deleting the account
 * led here, and kept for the same account's return where its session ended by itself. A link here
 * opened while signed in changes nothing.
 */
export async function LeftOnSignOut({ searchParams }: Pick<PageProps<"/login">, "searchParams">) {
  const [{ signedOut, deleted }, session] = await Promise.all([searchParams, getSession()]);
  if (session.kind !== "signed-out") return null;
  const left = signedOut === "1" || deleted === "1";
  return (
    <>
      <SignedOutConversation left={left} />
      {left && <ForgetForms />}
    </>
  );
}
