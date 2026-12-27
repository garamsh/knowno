import { studyDayStart } from "@/features/study";

import { formatDate, formatTime } from "../format";
import { labelOf, planLabels, providerLabels, termsLabel } from "../labels";
import type { UserPlan } from "../read-admin";
import type { Fact } from "./admin-section";

const sourceLabels = { admin: "관리자", unlimited: "관리자", store: "스토어 구독" } as const;

/**
 * What stands behind a user's plan now: its terms, the provider serving it with its model under it,
 * the admin's grant, where the plan comes from with a store grant's end or renewal, and the next
 * [renewal], "2026-12-01".
 */
export function planFacts(plan: UserPlan, renewal: string, timeZone: string): Fact[] {
  const { grant, entitlement } = plan;
  return [
    [
      "한도",
      entitlement === null
        ? "요금제 버전이 없어요"
        : termsLabel(entitlement.quota, entitlement.amount),
    ],
    ...(entitlement === null || entitlement.serving === null
      ? []
      : [
          [
            "모델",
            labelOf(providerLabels, entitlement.serving.provider),
            entitlement.serving.model,
          ] as const,
        ]),
    ...(grant === null
      ? []
      : [
          [
            `${planLabels[grant.plan] ?? grant.plan} 지정`,
            `${formatTime(grant.grantedAt, timeZone)}${grant.grantedByEmail === null ? "" : ` · ${grant.grantedByEmail}`}`,
          ] as const,
        ]),
    ...(plan.source === "none" ? [] : [["지정한 곳", sourceLabels[plan.source]] as const]),
    ...(plan.store === null
      ? []
      : [
          [
            plan.store.renews ? "구독 갱신" : "구독 끝",
            formatDate(plan.store.endsAt, timeZone),
          ] as const,
        ]),
    ...(grant === null || grant.endsAt === null
      ? []
      : [
          [
            grant.ended ? "끝난 날" : "마지막 날",
            formatDate(studyDayStart(grant.endsAt - 1, timeZone), timeZone),
          ] as const,
        ]),
    ["다음 갱신", renewal.replaceAll("-", ".")],
  ];
}
