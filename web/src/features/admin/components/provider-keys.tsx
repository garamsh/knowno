import Link from "next/link";

import { formatTime } from "../format";
import { labelOf, providerLabels } from "../labels";
import type { AiConfiguration, Provider, ProviderKey } from "../read-admin";
import { removeProviderKey } from "../remove-provider-key";
import { button, row } from "./admin-section";
import { Card, Tag } from "./admin-ui";
import { ConfirmAction } from "./confirm-action";
import { ProviderKeyForm } from "./provider-key-form";

/** The model a provider's key is checked with when no active configuration names one. */
const checkModels: Record<Provider, string> = {
  openrouter: "anthropic/claude-haiku-5.5",
  openai: "",
  anthropic: "claude-haiku-5-5",
};

/**
 * 제공자 키: each provider's key by its last four characters, with its removal and its form, which
 * the address opens for [editing].
 */
export function ProviderKeys({
  keys,
  configurations,
  editing,
  timeZone,
}: {
  keys: ProviderKey[];
  configurations: AiConfiguration[];
  editing: Provider | null;
  timeZone: string;
}) {
  return (
    <Card title="제공자 키">
      <p className="border-b border-hairline px-4 py-2.5 text-caption text-muted">
        키는 저장한 뒤 다시 볼 수 없고, 끝 네 자리만 보여요. 저장과 삭제는 10분 안에 로그인한
        관리자만 할 수 있어요.
      </p>
      <ul aria-label="제공자 키" className="divide-y divide-hairline">
        {keys.map((entry) => {
          const name = labelOf(providerLabels, entry.provider);
          const model =
            configurations.find((c) => c.label === "active" && c.provider === entry.provider)
              ?.model ?? checkModels[entry.provider];
          return (
            <li key={entry.provider} className={`${row} gap-2`}>
              <div className="flex flex-wrap items-center gap-2">
                <div className="flex min-w-0 flex-1 flex-col">
                  <span className="flex items-center gap-2">
                    <span className="text-body-strong">{name}</span>
                    {entry.inUse && <Tag tone="ok">사용 중</Tag>}
                  </span>
                  <span className="text-caption break-words text-muted">
                    {entry.key === null
                      ? "키 없음 · 이 제공자는 쓸 수 없어요"
                      : `끝자리 ${entry.key.lastFour} · ${formatTime(entry.key.setAt, timeZone)}${
                          entry.key.setByEmail === null ? "" : ` · ${entry.key.setByEmail}`
                        }`}
                  </span>
                </div>
                {editing !== entry.provider && (
                  <Link href={`/keys?key=${entry.provider}`} className={button.row}>
                    {entry.key === null ? "키 저장" : "키 바꾸기"}
                  </Link>
                )}
              </div>
              {editing === entry.provider && (
                <>
                  <ProviderKeyForm
                    provider={entry.provider}
                    name={name}
                    model={model}
                    replacing={entry.key !== null}
                  />
                  {/* One row of one size; a question opened in place takes a line of its own. */}
                  <div className="flex flex-wrap items-start gap-2 [&>*:has([role=group])]:basis-full">
                    {entry.key !== null && (
                      <ConfirmAction
                        compact
                        label="키 삭제"
                        question={`${name} 키를 삭제할까요?`}
                        confirmLabel="삭제"
                        disabled={entry.inUse}
                        action={removeProviderKey.bind(null, entry.provider)}
                      />
                    )}
                    <Link href="/keys" className={button.row}>
                      닫기
                    </Link>
                  </div>
                </>
              )}
            </li>
          );
        })}
      </ul>
    </Card>
  );
}
