import { Section } from "@/design/section";

import { formatDate, usd } from "../format";
import { labelOf, providerLabels } from "../labels";
import type { ModelCost } from "../read-admin";
import { Empty } from "./admin-section";
import { AdminTable, CellLabel, cellClass, rowClass } from "./admin-table";
import { Tag } from "./admin-ui";
import { ModelPriceForm } from "./model-price-form";
import { SheetButton } from "./sheet-button";

const head = [
  { label: "제공자" },
  { label: "모델" },
  { label: "호출", align: "end" },
  { label: "입력 토큰", align: "end" },
  { label: "출력 토큰", align: "end" },
  { label: "웹 검색", align: "end" },
  { label: "예상 비용", align: "end" },
  { label: "단가" },
] as const;

/**
 * What each model of 말랑이 used this UTC month and what that costs at the prices an admin
 * entered; a model without one shows its tokens and "단가 없음".
 */
export function AssistantCost({ costs, timeZone }: { costs: ModelCost[]; timeZone: string }) {
  return (
    <Section
      label="이번 달 사용량과 예상 비용"
      note="UTC 달력의 이번 달이에요. 예상 비용에는 캐시에 쓸 때 더 붙는 값이 빠져 있어요."
    >
      {costs.length === 0 ? (
        <Empty>사용 중인 모델도, 이번 달 사용한 기록도 없어요.</Empty>
      ) : (
        <AdminTable label="모델별 사용량" head={head}>
          {costs.map((cost) => (
            <tr key={`${cost.provider}:${cost.model}`} className={rowClass()}>
              <td className={cellClass()}>{labelOf(providerLabels, cost.provider)}</td>
              <td className={`${cellClass({ lead: true })} break-words`}>{cost.model}</td>
              {(
                [
                  ["호출", cost.calls],
                  ["입력 토큰", cost.inputTokens],
                  ["출력 토큰", cost.outputTokens],
                  ["웹 검색", cost.webSearches],
                ] as const
              ).map(([term, value]) => (
                <td key={term} className={cellClass({ align: "end" })}>
                  <CellLabel>{term}</CellLabel>
                  {value.toLocaleString("ko-KR")}
                </td>
              ))}
              <td className={`${cellClass({ align: "end" })} whitespace-nowrap`}>
                <CellLabel>예상 비용</CellLabel>
                {cost.usd === null ? <Tag tone="warn">단가 없음</Tag> : usd(cost.usd)}
              </td>
              <td className={cellClass()}>
                <span className="flex flex-wrap items-center gap-2">
                  {cost.price !== null && (
                    <span className="text-caption text-muted">
                      {formatDate(cost.price.setAt, timeZone)}부터
                    </span>
                  )}
                  <SheetButton
                    label={cost.price === null ? "단가 입력" : "단가 바꾸기"}
                    title="단가"
                    description={cost.model}
                  >
                    <ModelPriceForm
                      provider={cost.provider}
                      model={cost.model}
                      price={cost.price}
                    />
                  </SheetButton>
                </span>
              </td>
            </tr>
          ))}
        </AdminTable>
      )}
    </Section>
  );
}
