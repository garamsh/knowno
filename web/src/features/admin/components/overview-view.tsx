import Link from "next/link";
import type { ReactNode } from "react";

import { buttonClass } from "@/design/button";

import { recentDay, shortTime } from "../format";
import { actionLabels, labelOf, planLabels } from "../labels";
import { failureAlarm, failureRate, type OutcomeCounts, percent } from "../outcomes";
import type { SpanActivity, SpanPair } from "../activity";
import type { AssistantTotal } from "../costs";
import type { AuditEntry, NoteRow, OpenReports, PlanId } from "../read-admin";
import type { TriageAppeal } from "../read-triage";
import type { Amount, SpanUsage } from "../usage";
import { Card, cardLink, DayBars, type DayValue, Meter, Tag, type TagTone } from "./admin-ui";
import { Target } from "./audit-log";

/** How many things waiting and log entries the overview lists before "모두 보기". */
const listed = 4;

/** [current] against [previous] as a signed whole percent, or null when there is no base. */
function change({ current, previous }: SpanPair): string | null {
  if (previous === 0) return null;
  const value = Math.round(((current - previous) / previous) * 100);
  return value > 0 ? `+${String(value)}%` : value < 0 ? `−${String(-value)}%` : "0%";
}

/** A number, a day's average to one decimal. */
function figure(value: number): string {
  return Number.isInteger(value) ? value.toLocaleString("ko-KR") : value.toFixed(1);
}

const dollars = (value: number) => `$${value.toFixed(2)}`;

/** One figure of the span, with a line under it. */
function Kpi({
  label,
  value,
  delta = null,
  line,
  alarm = false,
}: {
  label: string;
  value: string;
  delta?: string | null;
  line: string;
  alarm?: boolean;
}) {
  return (
    <div className="flex min-w-0 flex-col bg-surface px-4.5 pt-3.75 pb-3.5 max-md:last:col-span-2">
      <dt className="text-caption leading-5 text-muted">{label}</dt>
      <dd className={`mt-0.75 text-figure ${alarm ? "text-bad" : "text-ink"}`}>{value}</dd>
      <dd className="mt-0.25 flex flex-wrap gap-1 text-caption leading-5 text-muted">
        {delta !== null && (
          <span className={delta.startsWith("+") ? "text-ok" : delta === "0%" ? "" : "text-bad"}>
            {delta}
          </span>
        )}
        {line}
      </dd>
    </div>
  );
}

/** One thing waiting on an operator: its kind, what it is, how old, and where it is handled. */
type Waiting = {
  key: string;
  kind: string;
  tone: TagTone;
  text: string;
  age: string;
  href: string;
  action: string;
};

/** What the models cost over a span or a month: the photos' estimate, 말랑이's and the triage's. */
export type CostSum = { photos: Amount; assistant: AssistantTotal; triageUsd: number };

const total = (cost: CostSum) => cost.photos.usd + cost.assistant.usd + cost.triageUsd;

const parts = (cost: CostSum) =>
  `사진 ${dollars(cost.photos.usd)}, 말랑이 ${dollars(cost.assistant.usd)}, 신고 AI ${dollars(cost.triageUsd)}`;

/**
 * 개요: the figures of the last [span] days against as many before, the users who studied and the
 * photos read each day, what waits on an operator, how the service stands, the newest log entries
 * and what the models cost.
 */
export function OverviewView({
  asOf,
  reports,
  notes,
  appeals,
  held,
  drafts,
  assistantDrafts,
  span,
  activity,
  studied,
  usage,
  photos,
  cost,
  month,
  status,
  failures,
  entries,
  timeZone,
}: {
  /** When the figures were read. */
  asOf: number;
  reports: OpenReports;
  /** The reported notes, the worst first. */
  notes: readonly NoteRow[];
  appeals: readonly TriageAppeal[];
  /** How many notes are held for a decision. */
  held: number;
  /** The plans with a photo-reading draft under test, in the plans' order. */
  drafts: readonly PlanId[];
  /** The plans with a 말랑이 draft under test. */
  assistantDrafts: readonly PlanId[];
  /** How many days the figures cover. */
  span: number;
  activity: SpanActivity;
  /** The users who studied each study day, oldest first. */
  studied: readonly DayValue[];
  usage: SpanUsage;
  /** The photos read each day, oldest first. */
  photos: readonly DayValue[];
  cost: CostSum;
  /** This UTC month so far. */
  month: CostSum;
  /** The service status card's lines. */
  status: ReactNode;
  /** The span's UTC days' recorded extractions. */
  failures: OutcomeCounts;
  entries: readonly AuditEntry[];
  timeZone: string;
}) {
  const rate = failureRate(failures);
  const oldestAppeal = appeals.reduce<number | null>(
    (oldest, appeal) =>
      oldest === null || appeal.appealedAt < oldest ? appeal.appealedAt : oldest,
    null,
  );
  const waiting: Waiting[] = [
    ...notes.map((note) => ({
      key: note.id,
      kind: "신고",
      tone: "bad" as const,
      text: `"${note.name}" 노트, 신고 ${String(note.reports)}건`,
      age: note.firstReportedAt === null ? "" : recentDay(note.firstReportedAt, timeZone, asOf),
      href: `/decks/${note.id}`,
      action: "검토",
    })),
    ...(oldestAppeal === null
      ? []
      : [
          {
            key: "appeals",
            kind: "이의",
            tone: "warn" as const,
            text: `숨긴 노트를 다시 봐 달라는 요청 ${String(appeals.length)}건`,
            age: recentDay(oldestAppeal, timeZone, asOf),
            href: "/reports?view=triage",
            action: "검토",
          },
        ]),
    ...(held === 0
      ? []
      : [
          {
            key: "held",
            kind: "점검",
            tone: "warn" as const,
            text: `공개 전 점검에서 걸린 노트 ${String(held)}개`,
            age: "",
            href: "/reports?view=held",
            action: "검토",
          },
        ]),
    ...drafts.map((plan) => ({
      key: `ai-${plan}`,
      kind: "초안",
      tone: "accent" as const,
      text: `사진 읽기 ${labelOf(planLabels, plan)} 초안, 관리자만 시험 중`,
      age: "",
      href: `/ai?plan=${plan}`,
      action: "열기",
    })),
    ...assistantDrafts.map((plan) => ({
      key: `assistant-${plan}`,
      kind: "초안",
      tone: "accent" as const,
      text: `말랑이 ${labelOf(planLabels, plan)} 초안, 관리자만 시험 중`,
      age: "",
      href: `/assistant?plan=${plan}`,
      action: "열기",
    })),
  ];
  // The list shows the worst reports first and every other kind, which no page lists as one.
  const others = waiting.filter((item) => item.kind !== "신고");
  const shown = [...waiting.filter((item) => item.kind === "신고").slice(0, listed), ...others];
  const count = reports.notes + waiting.length - notes.length;
  const last = `지난 ${String(span)}일`;
  const before = `그 전 ${String(span)}일`;
  const most = Math.max(cost.photos.usd, cost.assistant.usd, cost.triageUsd);
  const { unpriced } = cost.assistant;
  return (
    <>
      <dl className="grid grid-cols-2 gap-px overflow-hidden rounded-lg border border-hairline bg-hairline md:grid-cols-5">
        <Kpi
          label="학습한 사용자, 하루 평균"
          value={figure(activity.studiedDaily.current)}
          delta={change(activity.studiedDaily)}
          line={`${before} ${figure(activity.studiedDaily.previous)}`}
        />
        <Kpi
          label={`새 사용자, ${String(span)}일`}
          value={figure(activity.newUsers.current)}
          delta={change(activity.newUsers)}
          line={`${before} ${figure(activity.newUsers.previous)}`}
        />
        <Kpi
          label={`읽은 사진, ${String(span)}일`}
          value={figure(usage.current.photos)}
          delta={
            usage.previous === null
              ? null
              : change({ current: usage.current.photos, previous: usage.previous.photos })
          }
          line={
            usage.previous === null
              ? "비교할 기록이 없어요"
              : `${before} ${figure(usage.previous.photos)}`
          }
        />
        <Kpi
          label={`AI 예상 비용, ${String(span)}일`}
          value={dollars(total(cost))}
          line={parts(cost)}
        />
        <Kpi
          label={`사진 읽기 실패율, ${String(span)}일`}
          value={rate === null ? "–" : percent(rate)}
          alarm={rate !== null && rate > failureAlarm}
          line={
            rate === null
              ? "기록된 추출이 없어요"
              : `${String(failures.invalidOutput + failures.modelError)}건, 기준 5%`
          }
        />
      </dl>
      <div className="grid gap-4.5 xl:grid-cols-2">
        <Card
          title="하루에 학습한 사용자"
          action={
            <Link href="/users?sort=studied" className={cardLink}>
              사용자 보기
            </Link>
          }
        >
          <div className="px-4 py-3">
            <DayBars label="하루에 학습한 사용자" days={studied} width={768} height={210} />
          </div>
        </Card>
        <Card
          title="하루에 읽은 사진"
          action={
            <Link href="/ai" className={cardLink}>
              사진 읽기 보기
            </Link>
          }
        >
          <div className="px-4 py-3">
            <DayBars label="하루에 읽은 사진" days={photos} width={768} height={210} />
          </div>
        </Card>
        <Card
          title="처리할 일"
          meta={count > 0 && <Tag tone="bad">{count}</Tag>}
          action={
            <Link href="/reports" className={cardLink}>
              모두 보기
            </Link>
          }
        >
          {shown.length === 0 ? (
            <p className="px-4 py-3 text-muted">처리할 일이 없어요.</p>
          ) : (
            <ul aria-label="처리할 일" className="divide-y divide-hairline">
              {shown.map((item) => (
                <li key={item.key} className="flex min-h-11 items-center gap-2.5 px-4">
                  <Tag tone={item.tone}>{item.kind}</Tag>
                  <span className="min-w-0 flex-1 truncate">{item.text}</span>
                  <span className="shrink-0 text-caption text-muted">{item.age}</span>
                  <Link href={item.href} className={`${buttonClass("secondary", "header")} h-7`}>
                    {item.action}
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Card>
        <Card
          title="서비스 상태"
          action={
            <Link href="/ai?view=failures" className={cardLink}>
              실패 기록 보기
            </Link>
          }
        >
          {status}
        </Card>
        <Card
          title="최근 작업 기록"
          action={
            <Link href="/log" className={cardLink}>
              모두 보기
            </Link>
          }
        >
          {entries.length === 0 ? (
            <p className="px-4 py-3 text-muted">기록된 작업이 없어요.</p>
          ) : (
            <ul aria-label="최근 작업 기록" className="divide-y divide-hairline">
              {entries.slice(0, listed).map((entry) => (
                <li key={entry.id} className="flex min-h-11 items-center gap-2.5 px-4">
                  <span className="w-21 shrink-0 text-caption text-muted">
                    {shortTime(entry.at, timeZone)}
                  </span>
                  <span className="w-30 shrink-0 truncate">
                    {labelOf(actionLabels, entry.action)}
                  </span>
                  <span className="min-w-0 flex-1 truncate text-muted">
                    <Target entry={entry} />
                  </span>
                </li>
              ))}
            </ul>
          )}
        </Card>
        <Card title={`AI 예상 비용, ${String(span)}일`}>
          <dl className="flex flex-col gap-3 px-4 py-3">
            {(
              [
                ["사진 읽기", `${figure(cost.photos.photos)}장`, cost.photos.usd, "/ai"],
                ["말랑이", `${figure(cost.assistant.calls)}번`, cost.assistant.usd, "/assistant"],
                ["신고 AI", "", cost.triageUsd, "/reports?view=triage-settings"],
              ] as const
            ).map(([term, used, amount, href]) => (
              <div key={term} className="flex flex-col gap-1.75">
                <div className="flex gap-2">
                  <dt>
                    <Link href={href} className={cardLink}>
                      {term}
                    </Link>{" "}
                    <span className="text-caption text-muted">{used}</span>
                  </dt>
                  <dd className="ml-auto text-body-strong">{dollars(amount)}</dd>
                </div>
                <Meter share={most === 0 ? 0 : amount / most} />
              </div>
            ))}
            <div className="flex flex-col gap-1 border-t border-hairline pt-3">
              <div className="flex gap-2">
                <dt>이번 달, 지금까지</dt>
                <dd className="ml-auto text-body-strong">{dollars(total(month))}</dd>
              </div>
              <dd className="text-caption text-muted">{parts(month)}</dd>
              <dd className="text-caption text-muted">
                UTC 달력 기준이고, 캐시에 쓸 때 더 붙는 값은 빠져 있어요.
              </dd>
            </div>
          </dl>
        </Card>
      </div>
      <p className="text-caption text-muted">
        {last}을 {before}과 비교해요. 학습한 사용자와 새 사용자는 새벽 4시에 바뀌는 학습일로, 사진과
        비용은 UTC 날짜로 세요. 사진 비용은 모델마다 시험에서 잰 한 장 값으로 셈해요.
        {usage.unpricedModels.length > 0 &&
          ` 측정하지 않은 모델(${usage.unpricedModels.join(", ")})의 사진은 비용에서 빠졌어요.`}
        {unpriced.length > 0 &&
          ` 단가가 없는 말랑이 모델(${unpriced.join(", ")})은 합계에서 빠졌어요.`}
      </p>
    </>
  );
}
