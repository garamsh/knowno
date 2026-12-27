import { shortTime } from "../format";
import type { Job } from "../read-admin";
import type { ProviderStatus } from "../read-status";

/** One line of the card: a dot, amber or red only where something needs a look. */
function Line({
  tone,
  name,
  detail,
}: {
  tone: "ok" | "warn" | "bad";
  name: string;
  detail: string;
}) {
  const dot = { ok: "bg-ok", warn: "bg-warn", bad: "bg-bad" }[tone];
  return (
    <li className="flex min-h-11 flex-wrap items-center gap-x-2.5 px-4 py-1.5">
      <span aria-hidden className={`size-2 shrink-0 rounded-full ${dot}`} />
      <span className="min-w-0 break-words">{name}</span>
      <span className={`ml-auto text-caption ${tone === "bad" ? "text-bad" : "text-muted"}`}>
        {detail}
      </span>
    </li>
  );
}

const dollars = (value: number) => `$${value.toFixed(2)}`;

function providerLine(status: ProviderStatus | null) {
  const name = "OpenRouter";
  if (status === null) return <Line tone="warn" name={name} detail="상태를 읽지 못했어요" />;
  switch (status.state) {
    case "ok": {
      const left =
        status.remainingUsd === null ? "한도 없음" : `남은 한도 ${dollars(status.remainingUsd)}`;
      return (
        <Line
          tone="ok"
          name={name}
          detail={`${left} · 이번 달 ${dollars(status.monthUsd)} 사용 · 응답 ${(status.latencyMs / 1000).toFixed(1)}초`}
        />
      );
    }
    case "no_key":
      return <Line tone="warn" name={name} detail="저장된 키가 없어요" />;
    case "refused":
      return (
        <Line tone="bad" name={name} detail={`키를 받지 않았어요 (${String(status.status)})`} />
      );
    case "unreachable":
      return <Line tone="bad" name={name} detail="연결하지 못했어요" />;
    case "unreadable":
      return <Line tone="warn" name={name} detail="답을 읽지 못했어요" />;
  }
}

/**
 * How the model provider and the scheduled jobs stand: a job's last run, which says the job ran
 * and not that what it asked for worked, with only a failure in red.
 */
export function ServiceStatus({
  provider,
  jobs,
  timeZone,
}: {
  provider: ProviderStatus | null;
  /** Null when they could not be read. */
  jobs: Job[] | null;
  timeZone: string;
}) {
  return (
    <ul aria-label="서비스 상태" className="divide-y divide-hairline">
      {providerLine(provider)}
      {jobs === null ? (
        <Line tone="warn" name="예약 작업" detail="상태를 읽지 못했어요" />
      ) : (
        jobs.map((job) => (
          <Line
            key={job.name}
            tone={job.succeeded === false ? "bad" : "ok"}
            name={job.name}
            detail={
              job.lastRunAt === null
                ? "실행 기록 없음"
                : `마지막 실행 ${shortTime(job.lastRunAt, timeZone)}${job.succeeded === false ? " · 실패" : ""}`
            }
          />
        ))
      )}
    </ul>
  );
}
