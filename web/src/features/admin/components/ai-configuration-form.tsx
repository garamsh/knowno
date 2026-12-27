"use client";

import Link from "next/link";
import { useActionState } from "react";

import type { AiFormState } from "../ai-settings";
import { providerLabels } from "../labels";
import { saveAiConfiguration } from "../save-ai-configuration";
import { button, control, stacked } from "./admin-section";

/**
 * A plan's new provider, model and prompt version, saved as its one draft only after one call with
 * them parsed (ADR 0162); the draft serves admins until 모두에게 적용. [versions] are the prompt
 * versions, newest first.
 */
export function AiConfigurationForm({
  plan,
  name,
  provider,
  model,
  promptVersionId,
  versions,
  drafted,
  close,
}: {
  plan: string;
  name: string;
  provider: string;
  model: string;
  promptVersionId: number;
  versions: readonly number[];
  /** Whether the plan already has a draft, whose 모두에게 적용 is then the one primary. */
  drafted: boolean;
  /** Where 취소 leads. */
  close: string;
}) {
  const [state, action, pending] = useActionState<AiFormState, FormData>(saveAiConfiguration, {
    message: null,
    reauth: false,
  });
  return (
    <form action={action} aria-label={`${name} 새 초안`} className="flex flex-col gap-3.5 p-4">
      <input type="hidden" name="plan" value={plan} />
      <label className={stacked}>
        제공자
        <select name="provider" defaultValue={provider} className={control}>
          {Object.entries(providerLabels).map(([id, label]) => (
            <option key={id} value={id}>
              {label}
            </option>
          ))}
        </select>
      </label>
      <label className={stacked}>
        모델
        <input name="model" defaultValue={model} required className={control} />
      </label>
      <label className={stacked}>
        프롬프트
        <select name="prompt_version_id" defaultValue={promptVersionId} className={control}>
          {versions.map((id) => (
            <option key={id} value={id}>
              v{id}
            </option>
          ))}
        </select>
      </label>
      <p className="text-caption text-muted">
        저장하면 관리자만 먼저 써 봅니다. 결과를 본 뒤 모두에게 적용합니다.
      </p>
      <div className="flex justify-end gap-2">
        <Link href={close} className={button.secondary}>
          취소
        </Link>
        <button
          type="submit"
          disabled={pending}
          className={drafted ? button.secondary : button.primary}
        >
          {pending ? "확인하는 중…" : "초안으로 저장"}
        </button>
      </div>
      <p role="status" className="text-caption text-muted empty:hidden">
        {state.message}
      </p>
    </form>
  );
}
