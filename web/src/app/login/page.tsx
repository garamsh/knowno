import type { Metadata } from "next";
import { Suspense } from "react";

import { BrandMark } from "@/design/brand";
import { SignedOutConversation } from "@/features/assistant";
import { LegalLinks, SellerInfo } from "@/features/legal";
import {
  AppleSignInButton,
  CallbackError,
  DeletedNotice,
  EmailSignIn,
  getSession,
  SignInButton,
} from "@/features/account";

export const metadata: Metadata = { title: "로그인 · 알아몰라" };

/**
 * The sign-in page, the only page a signed-out visitor can open, as the phone's welcome draws
 * it: the stacked logo and what the app does on the ground's panel, then Google's, Apple's and the email
 * code's ways in and the terms the user agrees to.
 */
export default function LoginPage({ searchParams }: PageProps<"/login">) {
  return (
    <main className="flex min-h-dvh flex-col bg-surface">
      <div className="flex flex-1 flex-col items-center justify-center gap-6 rounded-b-panel bg-ground px-gutter py-10 text-center">
        <h1>
          <BrandMark mark="stacked" alt="알아몰라" className="h-auto w-stacked-lockup-width" />
        </h1>
        <p className="text-body whitespace-pre-line text-ink-2">
          {"밀어서 응답하고,\n잊을 때쯤 다시 만나는 암기 카드"}
        </p>
      </div>
      <div className="mx-auto flex w-full max-w-list flex-col gap-4 px-gutter pt-8 pb-4">
        <div className="flex flex-col gap-3">
          <SignInButton />
          <AppleSignInButton />
          <EmailSignIn />
          <Suspense>
            <CallbackError searchParams={searchParams} />
            <DeletedNotice searchParams={searchParams} />
            <KeptConversation searchParams={searchParams} />
          </Suspense>
        </div>
        <div className="flex flex-col text-center">
          <p className="text-caption text-muted">
            계속하면 이용약관과 개인정보 처리방침에 동의하는 것으로 봐요.
          </p>
          <LegalLinks />
        </div>
        <SellerInfo />
      </div>
    </main>
  );
}

/**
 * The conversation with 말랑이 this browser keeps, seen with no account signed in: forgotten where
 * signing out or deleting the account led here, and kept for the same account's return where its
 * session ended by itself. A link here opened while signed in changes nothing.
 */
async function KeptConversation({ searchParams }: Pick<PageProps<"/login">, "searchParams">) {
  const [{ signedOut, deleted }, session] = await Promise.all([searchParams, getSession()]);
  if (session.kind !== "signed-out") return null;
  return <SignedOutConversation left={signedOut === "1" || deleted === "1"} />;
}
