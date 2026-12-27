import Link from "next/link";

import { recentDay, shortDate } from "../format";
import { labelOf, planLabels } from "../labels";
import type { UserPage } from "../read-admin";
import { type UserListAddress, usersHref } from "../user-list";
import { Empty } from "./admin-section";
import { AdminTable, CellLabel, cellClass, Pager, rowClass } from "./admin-table";
import { Tag } from "./admin-ui";

const head = [
  { label: "이메일", width: "28%" },
  { label: "가입", width: "11%" },
  { label: "마지막 학습", width: "13%" },
  { label: "요금제", width: "12%" },
  { label: "노트", align: "end", width: "10%" },
  { label: "카드", align: "end", width: "12%" },
  { label: "상태", width: "14%" },
] as const;

/**
 * A page of the users' list as a table (ADR 0181), newest sign-up first: each user's email, which
 * opens its details beside the list, its sign-up, last study, plan, notes, cards and state, then
 * the pager.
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
      <div className="lg:[&_table]:table-fixed">
        <AdminTable label="사용자 목록" head={head}>
          {page.users.map((user) => {
            const current = user.id === address.user;
            const studied =
              user.lastAnswerAt === null ? "없음" : recentDay(user.lastAnswerAt, timeZone);
            return (
              <tr key={user.id} className={rowClass({ current, linked: true })}>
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
                  {shortDate(user.createdAt, timeZone)}
                </td>
                <td
                  className={`${cellClass()} whitespace-nowrap ${studied === "오늘" ? "" : "lg:text-muted"}`}
                >
                  <CellLabel>마지막 학습</CellLabel>
                  {studied}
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
                    {!user.admin && !user.suspended && (
                      <span className="text-caption text-muted">이용 중</span>
                    )}
                  </span>
                </td>
              </tr>
            );
          })}
        </AdminTable>
      </div>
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
