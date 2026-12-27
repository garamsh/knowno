import Link from "next/link";

import { shortTime } from "../format";
import { labelOf, planLabels } from "../labels";
import type { UserPage } from "../read-admin";
import { type UserListAddress, usersHref } from "../user-list";
import { Empty } from "./admin-section";
import { AdminTable, CellLabel, cellClass, Pager, rowClass } from "./admin-table";
import { Tag } from "./admin-ui";
import { TestAccountForm } from "./test-account-form";

const head = [
  { label: "선택", width: "52px" },
  { label: "이메일" },
  { label: "가입", width: "116px" },
  { label: "마지막 학습", width: "116px" },
  { label: "요금제", width: "88px" },
  { label: "이번 달 사진", align: "end", width: "104px" },
  { label: "노트", align: "end", width: "64px" },
  { label: "카드", align: "end", width: "72px" },
  { label: "상태", width: "128px" },
] as const;

/**
 * A page of the users' list as a table (ADR 0181): a box to pick the user by, their email, which
 * opens their details beside the list, sign-up and last study to the minute, plan, this month's
 * photos, notes, cards and state; under it what marks the picked ones as test accounts, then the
 * pager.
 */
export function UserTable({
  page,
  address,
  searched = false,
  timeZone,
}: {
  page: UserPage;
  address: UserListAddress;
  /** Whether a search narrowed the list, which the address does not say. */
  searched?: boolean;
  timeZone: string;
}) {
  if (page.users.length === 0) {
    const filtered = searched || address.plan !== null || address.status !== null;
    return (
      <Empty>
        {filtered
          ? "찾는 사용자가 없어요. 다른 단어나 조건으로 찾아보세요."
          : "사용자가 없어요. 누군가 가입하면 여기에 보여요."}
      </Empty>
    );
  }
  return (
    <div className="flex flex-col gap-3.5">
      <TestAccountForm>
        <div className="lg:[&_table]:min-w-240 lg:[&_table]:table-fixed">
          <AdminTable label="사용자 목록" head={head}>
            {page.users.map((user) => {
              const current = user.id === address.user;
              return (
                <tr key={user.id} className={rowClass({ current, linked: true })}>
                  <td className={cellClass()}>
                    {/* Over the row's link, so a press here picks the user and opens nothing. */}
                    <label className="relative z-10 flex size-8.5 items-center justify-center">
                      <input
                        type="checkbox"
                        name="user"
                        value={user.id}
                        aria-label={`${user.email} 고르기`}
                        className="size-4 accent-accent"
                      />
                    </label>
                  </td>
                  <td className={cellClass({ lead: true })}>
                    <Link
                      href={usersHref({ ...address, user: user.id })}
                      aria-current={current ? "true" : undefined}
                      className="block truncate after:absolute after:inset-0 focus-visible:outline-none after:focus-visible:outline-2 after:focus-visible:-outline-offset-2 after:focus-visible:outline-ink"
                    >
                      {user.email}
                    </Link>
                  </td>
                  <td className={`${cellClass()} whitespace-nowrap lg:text-muted`}>
                    <CellLabel>가입</CellLabel>
                    {shortTime(user.createdAt, timeZone)}
                  </td>
                  <td className={`${cellClass()} whitespace-nowrap lg:text-muted`}>
                    <CellLabel>마지막 학습</CellLabel>
                    {user.lastAnswerAt === null ? "없음" : shortTime(user.lastAnswerAt, timeZone)}
                  </td>
                  <td className={cellClass()}>
                    <CellLabel>요금제</CellLabel>
                    {user.plan === null ? (
                      "없음"
                    ) : user.plan === "free" ? (
                      labelOf(planLabels, user.plan)
                    ) : (
                      <Tag tone={user.plan === "special" ? "ok" : "accent"}>
                        {labelOf(planLabels, user.plan)}
                      </Tag>
                    )}
                  </td>
                  <td className={cellClass({ align: "end" })}>
                    <CellLabel>이번 달 사진</CellLabel>
                    {user.monthPhotos.toLocaleString("ko-KR")}
                  </td>
                  <td className={cellClass({ align: "end" })}>
                    <CellLabel>노트</CellLabel>
                    {user.decks.toLocaleString("ko-KR")}
                  </td>
                  <td className={cellClass({ align: "end" })}>
                    <CellLabel>카드</CellLabel>
                    {user.cards.toLocaleString("ko-KR")}
                  </td>
                  <td className={cellClass()}>
                    <span className="inline-flex items-center gap-1">
                      <CellLabel>상태</CellLabel>
                      {user.admin && <Tag tone="accent">관리자</Tag>}
                      {user.suspended && <Tag tone="bad">정지됨</Tag>}
                      {user.limitReached && <Tag tone="warn">한도 도달</Tag>}
                      {user.test && <Tag>시험</Tag>}
                      {!user.admin && !user.suspended && !user.limitReached && !user.test && (
                        <span className="text-caption text-muted">이용 중</span>
                      )}
                    </span>
                  </td>
                </tr>
              );
            })}
          </AdminTable>
        </div>
      </TestAccountForm>
      <Pager
        label="사용자 페이지"
        page={address.page}
        size={address.size}
        total={page.total}
        href={(shown) => usersHref({ ...address, page: shown, user: null })}
      />
    </div>
  );
}
