import Link from "next/link";

import { shortTime } from "../format";
import { labelOf, reasonLabels } from "../labels";
import type { CardReport } from "../read-admin";
import { Email, Empty } from "./admin-section";
import { AdminTable, CellLabel, cellClass, rowClass } from "./admin-table";

const head = [{ label: "카드" }, { label: "신고한 사람" }, { label: "사유" }, { label: "신고" }];

/**
 * The reported cards a model made, each as it was sent: its two sides, who reported it, why and
 * when. Read-only, since such a card belongs to no note to hide.
 */
export function CardReportList({
  reports,
  empty,
  timeZone,
}: {
  reports: CardReport[];
  empty: string;
  timeZone: string;
}) {
  if (reports.length === 0) return <Empty>{empty}</Empty>;
  return (
    <AdminTable label="신고된 카드 목록" head={head}>
      {reports.map((report) => (
        <tr key={report.id} className={rowClass()}>
          <td className={`${cellClass({ lead: true })} lg:min-w-60`}>
            {report.sides ? (
              <span className="flex flex-col gap-1 break-words whitespace-pre-line">
                <span className="text-body-strong">{report.sides.front}</span>
                <span className="text-ink-2">{report.sides.back}</span>
              </span>
            ) : (
              <span className="text-ink-2">내용을 읽을 수 없음</span>
            )}
          </td>
          <td className={`${cellClass()} break-words`}>
            <CellLabel>신고한 사람</CellLabel>
            <Link
              href={`/users/${report.reporter.id}`}
              className="underline-offset-4 hover:underline focus-visible:outline-2 focus-visible:outline-ink"
            >
              <Email email={report.reporter.email} />
            </Link>
          </td>
          <td className={cellClass()}>
            <CellLabel>사유</CellLabel>
            {labelOf(reasonLabels, report.reason)}
          </td>
          <td className={`${cellClass()} whitespace-nowrap`}>
            <CellLabel>신고</CellLabel>
            {shortTime(report.createdAt, timeZone)}
          </td>
        </tr>
      ))}
    </AdminTable>
  );
}
