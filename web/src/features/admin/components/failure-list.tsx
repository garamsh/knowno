import Link from "next/link";

import { formatTime } from "../format";
import { failureKinds, labelOf, planLabels } from "../labels";
import { type Failure, failurePageSize } from "../read-admin";
import { Empty } from "./admin-section";
import { AdminTable, CellLabel, cellClass, rowClass } from "./admin-table";
import { cardLink } from "./admin-ui";

/** The address of the failures, or of those before [before]. */
export function failuresHref(before?: string): string {
  const params = new URLSearchParams({ view: "failures" });
  if (before !== undefined) params.set("before", before);
  return `/ai?${params.toString()}`;
}

/**
 * The failed model calls of the last 90 days, newest first: when, under which plan and what kind,
 * with nothing of the user, and a link to the older ones after a full page.
 */
export function FailureList({ failures, timeZone }: { failures: Failure[]; timeZone: string }) {
  if (failures.length === 0) return <Empty>최근 90일에 기록된 실패가 없어요.</Empty>;
  const last = failures.at(-1);
  return (
    <div className="flex flex-col gap-3">
      <AdminTable
        label="실패 기록"
        head={[
          { label: "시각", width: "160px" },
          { label: "요금제", width: "120px" },
          { label: "종류" },
        ]}
      >
        {failures.map((failure, index) => (
          <tr key={`${failure.cursor}-${String(index)}`} className={rowClass()}>
            <td className={`${cellClass()} whitespace-nowrap text-muted`}>
              {formatTime(failure.at, timeZone)}
            </td>
            <td className={cellClass()}>
              <CellLabel>요금제</CellLabel>
              {labelOf(planLabels, failure.plan)}
            </td>
            <td className={cellClass({ lead: true })}>{labelOf(failureKinds, failure.kind)}</td>
          </tr>
        ))}
      </AdminTable>
      {failures.length === failurePageSize && last !== undefined && (
        <Link href={failuresHref(last.cursor)} className={`${cardLink} self-start`}>
          이전 기록 보기
        </Link>
      )}
    </div>
  );
}
