import Link from "next/link";
import { redirect } from "next/navigation";

import { AppIcon } from "@/design/app-icon";
import { ReadFailureMessage, unreachableMessage } from "@/design/read-failure";
import { SettingsGroup, SettingsLink } from "@/design/settings-list";
import { getSession, mcpLocked, planName, readMyPlan } from "@/features/account";
import { KeptConversation, readOwner } from "@/features/assistant";
import { readDeckList } from "@/features/decks";
import { readExamOpen } from "@/features/study";

/**
 * 설정's first page, as the phone's (ADR 0369): the account, then 내 플랜 and AI 연결, then 학습,
 * 화면 and 앱 정보, each opening a page of its own. While the server cannot be reached, "다시 시도"
 * takes the place of the rows that need it.
 */
export async function Profile() {
  const session = await getSession();
  switch (session.kind) {
    case "signed-in": {
      // 학습 holds the study time for an account its day is counted for, as exam mode is open, and
      // with a note, as the phone's does.
      const [plan, owner, open, read] = await Promise.all([
        readMyPlan(),
        readOwner(),
        readExamOpen(),
        readDeckList(),
      ]);
      const timed = open && !("failure" in read) && read.library.decks.length > 0;
      const locked = mcpLocked(plan);
      const study = <SettingsLink href="/account/study" icon="stack" title="학습" />;
      return (
        <>
          <div className="rounded-settings-group bg-surface">
            <Link
              href="/account/me"
              className="pressable flex min-h-settings-account items-center gap-4 rounded-settings-group px-4 py-3 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink"
            >
              <span
                aria-hidden
                className="flex size-avatar shrink-0 items-center justify-center rounded-full bg-hairline text-settings-bar"
              >
                {session.email.charAt(0).toUpperCase()}
              </span>
              <span className="min-w-0 flex-1 truncate text-settings-bar">{session.email}</span>
              <AppIcon name="chevron-right" className="size-4 text-muted" />
            </Link>
          </div>
          <SettingsGroup>
            <SettingsLink
              href="/account/plan"
              icon="star"
              title="내 플랜"
              value={plan === null ? "불러오지 못함" : planName(plan)}
            />
            <SettingsLink
              href="/account/connect"
              icon="plug"
              title="AI 연결"
              value={locked ? "플러스 전용" : undefined}
            />
          </SettingsGroup>
          <SettingsGroup>
            {timed
              ? study
              : owner !== null && <KeptConversation owner={owner}>{study}</KeptConversation>}
            <Rest />
          </SettingsGroup>
        </>
      );
    }
    case "unreachable":
      return (
        <>
          <ReadFailureMessage message={unreachableMessage} next="retry" />
          <SettingsGroup>
            <SettingsLink href="/account/connect" icon="plug" title="AI 연결" />
            <Rest />
          </SettingsGroup>
        </>
      );
    case "signed-out":
      redirect("/login");
  }
}

/** The rows that need no server. */
function Rest() {
  return (
    <>
      <SettingsLink href="/account/display" icon="contrast" title="화면" />
      <SettingsLink href="/account/about" icon="info" title="앱 정보" />
    </>
  );
}
