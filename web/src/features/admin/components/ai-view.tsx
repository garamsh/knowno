import { X } from "lucide-react";
import Link from "next/link";

import { activateAiConfiguration } from "../activate-ai-configuration";
import { clearAiTest } from "../clear-ai-test";
import { formatTime } from "../format";
import { labelOf, planLabels, providerLabels } from "../labels";
import { estimatedCost, usdPerPhoto } from "../model-costs";
import { failureAlarm, percent } from "../outcomes";
import type { AiConfiguration, ConfigurationResult, PlanId, PromptVersion } from "../read-admin";
import { savePrompt } from "../save-prompt";
import { Parts, row } from "./admin-section";
import { AdminTable, CellLabel, cellClass, rowClass } from "./admin-table";
import { Card, DayBars, type DayValue, Tag } from "./admin-ui";
import { AiConfigurationForm } from "./ai-configuration-form";
import { AiTrial } from "./ai-trial";
import { ConfirmAction } from "./confirm-action";
import { PromptChanges } from "./prompt-changes";
import { PromptForm } from "./prompt-form";
import { PromptVersions } from "./prompt-versions";
import { ChosenColumn } from "./side-panel";

const aiPlans: readonly PlanId[] = ["free", "pro", "max", "special"];

const plansHead = [
  { label: "요금제", width: "9%" },
  { label: "제공자", width: "13%" },
  { label: "모델", width: "25%" },
  { label: "프롬프트", width: "10%" },
  { label: "사진당 비용", align: "end", width: "12%" },
  { label: "읽은 사진", align: "end", width: "10%" },
  { label: "실패율", align: "end", width: "10%" },
  { label: "초안", width: "11%" },
] as const;

const resultsHead = [
  { label: "구성" },
  { label: "호출", align: "end" },
  { label: "카드 없음", align: "end" },
  { label: "형식 오류", align: "end" },
  { label: "모델 오류", align: "end" },
  { label: "실패율", align: "end" },
] as const;

/** How many UTC days the 사진 읽기 page's table and results may cover, the first the default. */
export const aiSpans = [7, 30] as const;

export type AiSpan = (typeof aiSpans)[number];

/** What 사진 읽기's address holds besides the plan's panel and the new version's form. */
export type AiAddress = { view: "results" | "prompts"; span: AiSpan };

/** 사진 읽기's address for [address], with [plan]'s panel open and the new version's form from [write]. */
export function aiHref(
  { view, span }: AiAddress,
  { plan, write }: { plan?: PlanId; write?: number | "active" } = {},
): string {
  const params = new URLSearchParams();
  if (view !== "results") params.set("view", view);
  if (span !== aiSpans[0]) params.set("span", String(span));
  if (plan !== undefined) params.set("plan", plan);
  if (write !== undefined) params.set("write", write === "active" ? "" : String(write));
  const search = params.toString();
  return search === "" ? "/ai" : `/ai?${search}`;
}

/** Whether [result] counts the photos [configuration] served: the same provider, model and prompt. */
function serves(configuration: AiConfiguration, result: ConfigurationResult): boolean {
  return (
    configuration.provider === result.provider &&
    configuration.model === result.model &&
    configuration.promptVersionId === result.promptVersionId
  );
}

/** A rate in words, drawn red over 5%. */
function Rate({ rate }: { rate: number }) {
  return <span className={rate > failureAlarm ? "text-bad" : undefined}>{percent(rate)}</span>;
}

/** [configuration] in words: its provider, model and prompt version. */
function describe(configuration: AiConfiguration): string {
  return `${labelOf(providerLabels, configuration.provider)} · ${configuration.model} · 프롬프트 v${String(configuration.promptVersionId)}`;
}

/** What [draft] changes against [active], as "제공자·모델 그대로 · 프롬프트 v9 → v10". */
function changes(active: AiConfiguration | null, draft: AiConfiguration): string {
  if (active === null) return describe(draft);
  const parts = [
    {
      name: "제공자",
      before: labelOf(providerLabels, active.provider),
      after: labelOf(providerLabels, draft.provider),
    },
    { name: "모델", before: active.model, after: draft.model },
    {
      name: "프롬프트",
      before: `v${String(active.promptVersionId)}`,
      after: `v${String(draft.promptVersionId)}`,
    },
  ];
  const kept = parts.filter((part) => part.before === part.after).map((part) => part.name);
  const changed = parts
    .filter((part) => part.before !== part.after)
    .map((part) => `${part.name} ${part.before} → ${part.after}`);
  if (changed.length === 0) return "지금 구성과 같아요";
  return [...(kept.length === 0 ? [] : [`${kept.join("·")} 그대로`]), ...changed].join(" · ");
}

/**
 * 사진 읽기 (ADR 0162, #650): under its tabs, each plan's active configuration, its provider, model
 * and prompt version, with its cost per photo, its photos and failure rate over the span and its
 * draft; the photos read and the failure rate of each day; each configuration's results over the
 * span; and beside them the chosen plan's panel and the prompt versions. The 프롬프트 tab holds the
 * form for a new version and the versions.
 */
export function AiView({
  configurations,
  versions,
  results,
  photos,
  planPhotos,
  rates,
  plan,
  chosen,
  address,
  diff,
  write,
  timeZone,
}: {
  configurations: AiConfiguration[];
  /** Every prompt version, newest first. */
  versions: PromptVersion[];
  /** Each configuration's results over the address's span of UTC days. */
  results: ConfigurationResult[];
  /** The photos read each day, oldest first. */
  photos: readonly DayValue[];
  /** Each plan's photos over the span. */
  planPhotos: Record<PlanId, number>;
  /** Each day's failure rate in percent, oldest first. */
  rates: readonly DayValue[];
  /** The plan whose panel is shown. */
  plan: PlanId;
  /** Whether the address names the plan, rather than the page choosing it. */
  chosen: boolean;
  address: AiAddress;
  /** The texts of the chosen plan's active prompt and its draft's, while the two differ. */
  diff: { before: string; after: string } | null;
  /** The new version's form, from the text it starts with, while the address opens it. */
  write: { text: string; basis: string } | null;
  timeZone: string;
}) {
  const find = (of: PlanId, label: "active" | "test") =>
    configurations.find((c) => c.plan === of && c.label === label) ?? null;
  const prompts = (
    <PromptVersions
      versions={versions}
      writeHref={(from) => aiHref({ ...address, view: "prompts" }, { write: from })}
      timeZone={timeZone}
    />
  );
  if (address.view === "prompts") {
    return (
      <div className="grid grid-cols-1 items-start gap-4.5 xl:grid-cols-[minmax(0,1fr)_--spacing(110)]">
        <div className="min-w-0">
          {write === null ? (
            <p className="text-muted">버전을 누르면 그 버전에서 새 버전을 써요.</p>
          ) : (
            <PromptForm
              initialText={write.text}
              note={`${write.basis}에서 시작해요. 저장해도 바로 쓰이지 않아요: 초안의 프롬프트로 골라 시험하고 적용해요. 모든 버전 뒤에는 함수에 고정된 출력 계약(카드의 필드와 규칙)이 함께 보내져서, 카드의 형식과 검사는 여기서 바뀌지 않아요.`}
              save={savePrompt}
            />
          )}
        </div>
        {prompts}
      </div>
    );
  }
  return (
    <div className="grid grid-cols-1 items-start gap-4.5 2xl:grid-cols-[minmax(0,1fr)_--spacing(110)]">
      <div className="flex min-w-0 flex-col gap-4.5">
        <Card title="요금제별 구성">
          <div className="lg:[&_table]:table-fixed lg:[&>div]:border-0">
            <AdminTable label="요금제별 사용 중인 구성" head={plansHead}>
              {aiPlans.map((shown) => {
                const active = find(shown, "active");
                const draft = find(shown, "test");
                const usd = active === null ? null : usdPerPhoto(active.model);
                const result = active === null ? undefined : results.find((r) => serves(active, r));
                return (
                  <tr key={shown} className={rowClass({ current: shown === plan, linked: true })}>
                    <td className={cellClass({ lead: true })}>
                      <Link
                        href={aiHref(address, { plan: shown })}
                        aria-current={shown === plan ? "true" : undefined}
                        className="after:absolute after:inset-0 focus-visible:outline-none after:focus-visible:outline-2 after:focus-visible:-outline-offset-2 after:focus-visible:outline-ink"
                      >
                        {planLabels[shown] ?? shown}
                      </Link>
                    </td>
                    <td className={cellClass()}>
                      <CellLabel>제공자</CellLabel>
                      {active === null ? "구성 없음" : labelOf(providerLabels, active.provider)}
                    </td>
                    <td className={`${cellClass()} break-words`}>
                      <CellLabel>모델</CellLabel>
                      <Parts text={active?.model ?? "—"} />
                    </td>
                    <td className={cellClass()}>
                      <CellLabel>프롬프트</CellLabel>
                      {active === null ? "—" : `v${String(active.promptVersionId)}`}
                    </td>
                    <td className={cellClass({ align: "end" })}>
                      <CellLabel>사진당 비용</CellLabel>
                      {usd === null ? "측정 없음" : estimatedCost(1, usd)}
                    </td>
                    <td className={cellClass({ align: "end" })}>
                      <CellLabel>읽은 사진</CellLabel>
                      {planPhotos[shown].toLocaleString("ko-KR")}
                    </td>
                    <td className={cellClass({ align: "end" })}>
                      <CellLabel>실패율</CellLabel>
                      {result?.failureRate == null ? (
                        <span className="text-muted">기록 없음</span>
                      ) : (
                        <Rate rate={result.failureRate} />
                      )}
                    </td>
                    <td className={cellClass()}>
                      <CellLabel>초안</CellLabel>
                      {draft === null ? (
                        <span className="text-muted">없음</span>
                      ) : (
                        <Tag tone="warn">시험 중</Tag>
                      )}
                    </td>
                  </tr>
                );
              })}
            </AdminTable>
          </div>
        </Card>
        <div className="grid gap-4.5 xl:grid-cols-2">
          <Card title="읽은 사진">
            <div className="px-4 py-3">
              <DayBars label="읽은 사진" days={photos} width={540} height={220} />
            </div>
          </Card>
          <Card title="실패율" action={<span className="text-caption text-muted">기준 5%</span>}>
            <div className="px-4 py-3">
              <DayBars label="실패율" days={rates} width={540} height={220} unit="%" quiet />
            </div>
          </Card>
        </div>
        <Card
          title={`결과 · ${String(address.span)}일 (구성별)`}
          meta={<span className="text-caption text-muted">UTC 날짜 기준</span>}
        >
          {results.length === 0 ? (
            <p className="px-4 py-3 text-muted">
              최근 {address.span}일에 기록된 추출이 없어요. 사진으로 카드를 만들면 여기에 쌓여요.
            </p>
          ) : (
            <div className="lg:[&>div]:border-0">
              <ResultsTable
                label={`결과 · ${String(address.span)}일 (구성별)`}
                results={results}
                configurations={configurations}
              />
            </div>
          )}
        </Card>
      </div>
      <ChosenColumn
        label={`${planLabels[plan] ?? plan} 구성`}
        chosen={chosen}
        close={aiHref(address)}
      >
        <Panel
          plan={plan}
          active={find(plan, "active")}
          draft={find(plan, "test")}
          versions={versions}
          diff={diff}
          close={aiHref(address)}
          timeZone={timeZone}
        />
        {prompts}
      </ChosenColumn>
    </div>
  );
}

/** Each configuration's [results], the active ones and the drafts marked. */
function ResultsTable({
  label,
  results,
  configurations,
}: {
  label: string;
  results: ConfigurationResult[];
  configurations: AiConfiguration[];
}) {
  return (
    <AdminTable label={label} head={resultsHead}>
      {results.map((result) => {
        const marks = [
          ...(configurations.some((c) => c.label === "active" && serves(c, result))
            ? ["(사용 중)"]
            : []),
          ...(configurations.some((c) => c.label === "test" && serves(c, result))
            ? ["(테스트)"]
            : []),
        ];
        return (
          <tr
            key={`${result.provider} ${result.model} ${String(result.promptVersionId)}`}
            className={rowClass()}
          >
            <td className={`${cellClass({ lead: true })} break-words`}>
              <Parts
                text={[
                  labelOf(providerLabels, result.provider),
                  result.model,
                  `v${String(result.promptVersionId)}`,
                ].join(" · ")}
              />
              {marks.length === 0 ? "" : ` ${marks.join(" ")}`}
            </td>
            <td className={cellClass({ align: "end" })}>
              <CellLabel>호출</CellLabel>
              {result.calls.toLocaleString("ko-KR")}
            </td>
            <td className={cellClass({ align: "end" })}>
              <CellLabel>카드 없음</CellLabel>
              {result.noCards.toLocaleString("ko-KR")}
            </td>
            <td className={cellClass({ align: "end" })}>
              <CellLabel>형식 오류</CellLabel>
              {result.invalidOutput.toLocaleString("ko-KR")}
            </td>
            <td className={cellClass({ align: "end" })}>
              <CellLabel>모델 오류</CellLabel>
              {result.modelError.toLocaleString("ko-KR")}
            </td>
            <td className={`${cellClass({ align: "end" })} text-body-strong`}>
              <CellLabel>실패율</CellLabel>
              {result.failureRate === null ? "기록 없음" : <Rate rate={result.failureRate} />}
            </td>
          </tr>
        );
      })}
    </AdminTable>
  );
}

/**
 * One plan's panel: its draft against its active configuration, the lines its prompt changes,
 * collapsed, the trial, 테스트 끝내기 and 모두에게 적용, each asked first, then the form for a new
 * draft; without a draft, its active configuration and the same form.
 */
function Panel({
  plan,
  active,
  draft,
  versions,
  diff,
  close,
  timeZone,
}: {
  plan: PlanId;
  active: AiConfiguration | null;
  draft: AiConfiguration | null;
  versions: PromptVersion[];
  diff: { before: string; after: string } | null;
  /** Where 닫기 and 취소 lead. */
  close: string;
  timeZone: string;
}) {
  const name = planLabels[plan] ?? plan;
  const basis = draft ?? active;
  const usd = active === null ? null : usdPerPhoto(active.model);
  return (
    <Card
      title={draft === null ? `${name} 구성 바꾸기` : `${name} · 초안 (관리자만 테스트 중)`}
      action={
        <Link
          href={close}
          aria-label="닫기"
          className="flex size-8.5 items-center justify-center rounded-md text-muted focus-visible:outline-2 focus-visible:outline-ink"
        >
          <X aria-hidden className="size-4.5" />
        </Link>
      }
    >
      <div className="flex flex-col divide-y divide-hairline border-b border-hairline">
        <div className={row}>
          <h3 className="text-body-strong break-words">
            <Parts
              text={
                draft === null
                  ? active === null
                    ? "사용 중인 구성이 없어요"
                    : describe(active)
                  : changes(active, draft)
              }
            />
          </h3>
          {draft !== null && active !== null && (
            <p className="text-caption text-muted break-words">
              지금 구성: <Parts text={describe(active)} />
            </p>
          )}
          {draft === null ? (
            <p className="text-caption text-muted">
              {usd === null ? "이 모델은 측정한 비용이 없어요." : `사진당 ${estimatedCost(1, usd)}`}
            </p>
          ) : (
            <p className="text-caption text-muted">
              관리자만 써요 · {formatTime(draft.createdAt, timeZone)}
              {draft.createdByEmail === null ? "" : ` · ${draft.createdByEmail}`}
            </p>
          )}
        </div>
        {diff !== null && draft !== null && active !== null && (
          <PromptChanges
            from={active.promptVersionId}
            to={draft.promptVersionId}
            before={diff.before}
            after={diff.after}
          />
        )}
        {draft !== null && active !== null && (
          <AiTrial name={name} draftId={draft.id} activeId={active.id} />
        )}
        {draft !== null && (
          <div className="flex flex-wrap items-start gap-2 px-4 py-3">
            <ConfirmAction
              label="테스트 끝내기"
              question="테스트를 끝낼까요? 관리자도 지금 구성을 쓰게 돼요."
              confirmLabel="끝내기"
              action={clearAiTest.bind(null, plan)}
            />
            <ConfirmAction
              primary
              label="모두에게 적용"
              question={`${name} 사용자 모두에게 이 초안을 적용할까요?`}
              confirmLabel="적용"
              action={activateAiConfiguration.bind(null, plan)}
            />
          </div>
        )}
      </div>
      <h3 className="px-4 pt-3 text-body-strong">새 초안</h3>
      <AiConfigurationForm
        key={plan}
        plan={plan}
        name={name}
        provider={basis?.provider ?? "openrouter"}
        model={basis?.model ?? ""}
        promptVersionId={basis?.promptVersionId ?? versions[0]?.id ?? 0}
        versions={versions.map((version) => version.id)}
        drafted={draft !== null}
        close={close}
      />
    </Card>
  );
}
