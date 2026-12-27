"use client";

import { useActionState } from "react";

import { buttonClass } from "@/design/button";
import { signOut, type SignOutState } from "@/features/account/actions";

import type { AiFormState } from "../ai-settings";
import type { ModelPrice } from "../read-admin";
import { setModelPrice } from "../set-model-price";
import { button, field, formInput, formLine, group } from "./admin-section";

const prices = [
  ["input", "입력, 100만 토큰", "inputUsd"],
  ["cacheRead", "캐시에서 읽은 입력, 100만 토큰", "cacheReadUsd"],
  ["output", "출력, 100만 토큰", "outputUsd"],
  ["search", "웹 검색, 1,000번", "searchUsd"],
] as const;

/**
 * One model's price in dollars, saved to hold from now on; what was used before keeps the price
 * then in effect. A sign-in older than 10 minutes is asked again, as for a provider's key.
 */
export function ModelPriceForm({
  provider,
  model,
  price,
}: {
  provider: string;
  model: string;
  price: ModelPrice | null;
}) {
  const [state, action, pending] = useActionState<AiFormState, FormData>(setModelPrice, {
    message: null,
    reauth: false,
  });
  const [signedOut, signOutAction, signingOut] = useActionState<SignOutState>(signOut, {
    error: null,
  });
  return (
    <form action={action} aria-label={`${model} 단가`} className="flex flex-col gap-3 pt-2">
      <input type="hidden" name="provider" value={provider} />
      <input type="hidden" name="model" value={model} />
      <div className={group}>
        {prices.map(([name, label, key]) => (
          <label key={name} className={formLine}>
            <span className="text-body">{label} ($)</span>
            <input
              name={name}
              type="number"
              inputMode="decimal"
              min={0}
              max={10000}
              step="any"
              required
              defaultValue={price?.[key]}
              className={`${field} ${formInput} w-32`}
            />
          </label>
        ))}
      </div>
      <p role="status" className="px-1 text-caption text-muted empty:hidden">
        {state.message}
      </p>
      {state.reauth && (
        <button
          type="submit"
          formAction={signOutAction}
          formNoValidate
          disabled={signingOut}
          className={button.secondary}
        >
          다시 로그인
        </button>
      )}
      <p className="text-caption text-muted empty:hidden">{signedOut.error}</p>
      <button type="submit" disabled={pending} className={`${buttonClass("primary", "cta")} mt-2`}>
        단가 저장
      </button>
    </form>
  );
}
