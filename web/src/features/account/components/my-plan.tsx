import { SettingsGroup, SettingsValue } from "@/design/settings-list";

import type { MyPlan as Plan } from "../read-my-plan";

const names = { free: "무료", pro: "플러스", max: "프로" } as const;

/** [plan]'s name, as 설정's rows say it. */
export function planName(plan: Plan): string {
  return names[plan.plan];
}

/** [time] as a date in [timeZone], as "2026년 12월 1일". */
function dateOf(time: number, timeZone: string): string {
  return new Intl.DateTimeFormat("ko-KR", {
    timeZone,
    year: "numeric",
    month: "long",
    day: "numeric",
  }).format(time);
}

/**
 * "내 플랜", the phone's page read-only: the plan, the photos used and the limit, and a store
 * plan's end or renewal. The web sells nothing, so it only says where a plan is bought: 플러스 in
 * the app on 무료, a store plan in the store it was bought in. An admin or a 무제한 user, or a
 * plan an admin gave, is told nothing to buy.
 */
export function MyPlan({ plan, timeZone }: { plan: Plan; timeZone: string }) {
  const store = plan.source === "store";
  const note = store
    ? "구독은 구매한 스토어에서 관리해요."
    : plan.source === "none" && plan.plan === "free"
      ? "플러스는 알아몰라 앱의 내 플랜에서 시작할 수 있어요."
      : undefined;
  return (
    <SettingsGroup label="내 플랜" note={note}>
      <SettingsValue title="플랜" value={planName(plan)} />
      <SettingsValue
        title="사진"
        value={
          plan.photoLimit === null
            ? "제한 없이 쓸 수 있어요"
            : plan.used > plan.photoLimit
              ? `${String(plan.photoLimit)}장을 다 썼어요`
              : `${String(plan.used)}/${String(plan.photoLimit)}장`
        }
      />
      {store && plan.endsAt !== null && (
        <SettingsValue
          title={plan.renews ? "다음 갱신" : "이용 기간"}
          value={
            plan.renews ? dateOf(plan.endsAt, timeZone) : `${dateOf(plan.endsAt, timeZone)}까지`
          }
        />
      )}
    </SettingsGroup>
  );
}
