import Link from "next/link";

import { shortDate } from "../format";
import type { PromptVersion } from "../read-admin";
import { Card, cardLink, Tag } from "./admin-ui";

/** A version's labels in words: 사용 중 for an active configuration's, 초안에서 사용 for a draft's. */
function labelWords(version: PromptVersion): { word: string; tone: "ok" | "warn" }[] {
  return [
    ...(version.labels.includes("active") ? [{ word: "사용 중", tone: "ok" as const }] : []),
    ...(version.labels.includes("test") ? [{ word: "초안에서 사용", tone: "warn" as const }] : []),
  ];
}

/**
 * 프롬프트 버전: every version, newest first, each opening the form from it at [writeHref], and 새
 * 버전, which opens it from the active version.
 */
export function PromptVersions({
  versions,
  writeHref,
  timeZone,
}: {
  versions: PromptVersion[];
  writeHref: (from: number | "active") => string;
  timeZone: string;
}) {
  return (
    <Card
      title="프롬프트 버전"
      action={
        <Link href={writeHref("active")} className={cardLink}>
          새 버전
        </Link>
      }
    >
      {versions.length === 0 ? (
        <p className="px-4 py-3 text-muted">저장된 버전이 없어요. 새 버전을 써 보세요.</p>
      ) : (
        <ul aria-label="프롬프트 버전" className="divide-y divide-hairline">
          {versions.map((version) => (
            <li key={version.id}>
              <Link
                href={writeHref(version.id)}
                className="pressable flex min-h-11 items-center gap-2.5 px-4 py-2 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink"
              >
                <span className="w-7.5 shrink-0 text-body-strong">v{version.id}</span>
                <span className="flex min-w-0 flex-1 flex-wrap items-center gap-2 text-muted">
                  {labelWords(version).map(({ word, tone }) => (
                    <Tag key={word} tone={tone}>
                      {word}
                    </Tag>
                  ))}
                  <span className="min-w-0 break-words">{version.note}</span>
                </span>
                <span className="shrink-0 text-caption text-muted">
                  {shortDate(version.createdAt, timeZone)}
                </span>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </Card>
  );
}
