import { X } from "lucide-react";
import Link from "next/link";
import { type ReactNode, useId } from "react";

import { formatTime, shortTime } from "../format";
import { actionLabels, labelOf, planLabels, signInLabels, termsLabel } from "../labels";
import { revokePlan } from "../revoke-plan";
import type { AdminUser } from "../read-admin";
import { setTestAccounts } from "../set-test-accounts";
import { ConfirmAction } from "./confirm-action";
import { Email, type Fact, Parts } from "./admin-section";
import { Meter, PageBody, PageHeader, Tag } from "./admin-ui";
import { GiftForm } from "./gift-form";
import { GrantPlanForm } from "./grant-plan-form";
import { SheetButton } from "./sheet-button";
import { SheetConfirm } from "./sheet-confirm";
import { UserDecks } from "./user-decks";
import { UserGifts } from "./user-gifts";
import { planFacts } from "./user-plan";
import { SuspensionActions, SuspensionState } from "./user-suspension";

const closeLink =
  "flex size-8.5 shrink-0 items-center justify-center rounded-md text-ink-2 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink";

/** The two columns the terms and values stand in. */
const values = "grid grid-cols-[--spacing(30)_minmax(0,1fr)] gap-y-2.25";

/** Terms and their values in two columns, each term in `ink-2`. */
function Values({ facts }: { facts: readonly Fact[] }) {
  return facts.map(([term, value, detail]) => (
    <div key={term} className="contents">
      <dt className="text-ink-2">{term}</dt>
      <dd className="min-w-0 break-words">
        <Parts text={value} />
        {detail !== undefined && <span className="block text-caption text-muted">{detail}</span>}
      </dd>
    </div>
  ));
}

/** A group of the user's facts under its heading, ruled off from the one above. */
function Part({ label, children }: { label: string; children: ReactNode }) {
  const id = useId();
  return (
    <section aria-labelledby={id} className="flex flex-col border-t border-hairline">
      <h2 id={id} className="px-5 pt-3.5 pb-1.5 text-body-strong">
        {label}
      </h2>
      {children}
    </section>
  );
}

/**
 * Everything about one user: the account's facts with its plan, which 바꾸기 changes in the shared
 * sheet and 무료로 되돌리기 ends while a grant stands, its photos against its limit, what an admin
 * gave, where the server gives gifts, every note, and last the suspension. On its own page its
 * email heads the page; as the users' side [panel] its header holds 닫기 (ADR 0181).
 */
export function UserView({
  user,
  timeZone,
  panel,
}: {
  user: AdminUser;
  timeZone: string;
  /** Where 닫기 leads, when the view sits beside the list. */
  panel?: { close: string };
}) {
  const { entitlement } = user.plan;
  const { gifts, readAt } = user;
  // Where the Plus gifts still held end, which the next one follows.
  const plusEnds = (gifts ?? []).flatMap((gift) =>
    gift.kind === "plus" && gift.revokedAt === null && gift.endsAt > readAt ? [gift.endsAt] : [],
  );
  const account: Fact[] = [
    ["가입", formatTime(user.createdAt, timeZone)],
    [
      "가입 방법",
      user.providers.map((provider) => labelOf(signInLabels, provider)).join(", ") || "없어요",
    ],
    [
      "마지막 학습",
      user.lastAnswerAt === null ? "없어요" : formatTime(user.lastAnswerAt, timeZone),
    ],
    [
      "노트와 카드",
      `${user.decks.toLocaleString("ko-KR")}개, ${user.cards.toLocaleString("ko-KR")}장`,
    ],
  ];
  const tags = (
    <>
      {user.admin && <Tag tone="accent">관리자</Tag>}
      {user.suspension !== null && <Tag tone="bad">정지됨</Tag>}
      {user.test && <Tag>시험 계정</Tag>}
    </>
  );
  const revoke = user.plan.grant !== null && (
    // A text button keeps 4 px beside its words, which this takes back to the terms' column.
    <div className="-ml-1">
      <SheetConfirm
        look="text"
        label="무료로 되돌리기"
        question={`${user.email}의 요금제를 무료로 되돌릴까요?`}
        consequence="지정한 요금제를 끝내고 바로 무료로 돌아가요."
        confirmLabel="무료로 되돌리기"
        action={revokePlan.bind(null, user.id)}
      />
    </div>
  );
  const facts = (
    <div className="flex flex-col gap-2.25 px-5 py-3.5">
      {/* One block to the eye, two named groups to a screen reader. */}
      <section aria-label="요금제" className="flex flex-col gap-2.25">
        <dl className={values}>
          <dt className="text-ink-2">요금제</dt>
          <dd className="flex min-w-0 flex-wrap items-center gap-2">
            <Tag tone={entitlement === null || entitlement.plan === "free" ? "neutral" : "accent"}>
              {entitlement === null ? "없음" : planLabels[entitlement.plan]}
            </Tag>
            {tags}
            {/* The 34 px button stands in a 20 px line, as the design draws this row. */}
            <span className="-my-1.75 ml-auto flex items-center">
              <SheetButton label="요금제 바꾸기" title="요금제 바꾸기" description={user.email}>
                <GrantPlanForm userId={user.id} />
              </SheetButton>
            </span>
          </dd>
          <Values facts={planFacts(user.plan, user.renewal, timeZone)} />
        </dl>
        {revoke}
      </section>
      <section aria-label="계정">
        <dl className={values}>
          <Values facts={account} />
          {entitlement !== null && (
            <>
              <dt className="text-ink-2">
                {entitlement.quota === "monthly" ? "이번 달 사진" : "오늘 사진"}
              </dt>
              <dd className="flex min-w-0 flex-col gap-1.5">
                <span>
                  {entitlement.used.toLocaleString("ko-KR")}장{" "}
                  <span className="text-muted">
                    / {termsLabel(entitlement.quota, entitlement.amount)}
                  </span>
                </span>
                {entitlement.amount !== null && entitlement.amount > 0 && (
                  <Meter share={entitlement.used / entitlement.amount} />
                )}
              </dd>
            </>
          )}
        </dl>
      </section>
    </div>
  );
  const notes = (
    <Part label="노트">
      <UserDecks decks={user.allDecks} />
    </Part>
  );
  const log = (
    <Part label="작업 기록">
      {user.entries.length === 0 ? (
        <p className="px-5 pb-3.5 text-muted">이 사용자에게 한 작업이 없어요.</p>
      ) : (
        <ul aria-label="작업 기록" className="flex flex-col gap-1.5 px-5 pb-3.5">
          {user.entries.slice(0, 10).map((entry) => (
            <li key={entry.id} className="flex justify-between gap-3">
              <span className="min-w-0 break-words">{labelOf(actionLabels, entry.action)}</span>
              <span className="shrink-0 text-caption whitespace-nowrap text-muted">
                {shortTime(entry.at, timeZone)}
              </span>
            </li>
          ))}
        </ul>
      )}
    </Part>
  );
  const test = (
    <section aria-label="시험 계정" className="border-t border-hairline px-5 py-3.5">
      <ConfirmAction
        compact
        label={user.test ? "시험 표시 풀기" : "시험 계정으로 표시"}
        question={user.test ? "시험 표시를 풀까요?" : "시험 계정으로 표시할까요? 숫자에서 빠져요."}
        confirmLabel={user.test ? "표시 풀기" : "표시하기"}
        action={setTestAccounts.bind(null, [user.id], !user.test)}
      />
    </section>
  );
  const given = gifts !== null && (
    <Part label="선물">
      <div className="px-5 pb-1.5">
        <SheetButton label="지급하기" title="지급하기" description={user.email}>
          <GiftForm
            userId={user.id}
            plusEndsAt={plusEnds.length === 0 ? null : Math.max(...plusEnds)}
          />
        </SheetButton>
      </div>
      <UserGifts gifts={gifts} email={user.email} timeZone={timeZone} now={readAt} />
    </Part>
  );
  const suspension = (
    <section
      aria-label="계정 정지"
      className="mt-auto flex flex-col gap-2 border-t border-hairline px-5 py-3.5"
    >
      {user.suspension !== null && (
        <SuspensionState suspension={user.suspension} timeZone={timeZone} />
      )}
      <SuspensionActions userId={user.id} email={user.email} suspension={user.suspension} />
    </section>
  );
  if (panel === undefined) {
    return (
      <>
        <PageHeader title={<Email email={user.email} />} />
        <PageBody>
          <div className="grid items-start gap-4.5 xl:grid-cols-2">
            <div className="flex flex-col overflow-hidden rounded-lg border border-hairline bg-surface">
              {facts}
              {given}
              {test}
              {suspension}
            </div>
            <div className="flex flex-col overflow-hidden rounded-lg border border-hairline bg-surface [&>section]:border-t-0">
              {notes}
              <div className="border-t border-hairline">{log}</div>
            </div>
          </div>
        </PageBody>
      </>
    );
  }
  return (
    <>
      <header className="flex min-h-14 shrink-0 items-center gap-2 border-b border-hairline px-5 py-2">
        <h2 className="min-w-0 flex-1 text-headline break-words">
          <Email email={user.email} />
        </h2>
        <nav aria-label="사용자 보기" className="flex">
          <Link href={panel.close} aria-label="닫기" className={closeLink}>
            <X aria-hidden className="size-4.5" />
          </Link>
        </nav>
      </header>
      {facts}
      {given}
      {notes}
      {log}
      {test}
      {suspension}
    </>
  );
}
