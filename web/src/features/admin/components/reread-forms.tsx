"use client";

import { type SubmitEvent, startTransition, useActionState, useRef, useState } from "react";

import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";
import { signOut, type SignOutState } from "@/features/account/actions";

import { providerLabels } from "../labels";
import type { RereadModel, RereadTerms } from "../read-rereads";
import { setRereadModel, type RereadModelState } from "../set-reread-model";
import { setRereadTerms, type RereadTermsState } from "../set-reread-terms";
import { button, field, formInput, formLine, group } from "./admin-section";
import { ModelPriceForm } from "./model-price-form";

const limits = [
  ["month_limit", "한 달 한도", "monthLimit"],
  ["day_limit", "하루 한도", "dayLimit"],
] as const;

/**
 * One plan's reread terms, an empty limit none. Opening a closed plan is asked first, since until
 * the privacy policy takes effect only the testing plan is opened.
 */
export function RereadTermsForm({ name, terms }: { name: string; terms: RereadTerms }) {
  const [state, action, pending] = useActionState<RereadTermsState, FormData>(setRereadTerms, {
    message: null,
  });
  const [asking, setAsking] = useState<FormData | null>(null);
  const opens = useRef<HTMLInputElement>(null);
  const submit = (event: SubmitEvent<HTMLFormElement>) => {
    if (terms.open || !opens.current?.checked) return;
    event.preventDefault();
    setAsking(new FormData(event.currentTarget));
  };
  return (
    <form
      action={action}
      onSubmit={submit}
      aria-label={`${name} 다시 읽기`}
      className="flex flex-col gap-3 pt-2"
    >
      <input type="hidden" name="plan" value={terms.plan} />
      <div className={group}>
        <label className={formLine}>
          <span className="text-body">열림</span>
          <input
            ref={opens}
            type="checkbox"
            name="open"
            defaultChecked={terms.open}
            className="size-5 shrink-0 accent-ink"
          />
        </label>
        {limits.map(([name_, label, key]) => (
          <label key={name_} className={formLine}>
            <span className="text-body">{label}</span>
            <input
              name={name_}
              type="number"
              min={0}
              max={1000}
              step={1}
              placeholder="한도 없음"
              defaultValue={terms[key] ?? ""}
              className={`${field} ${formInput} w-32`}
            />
          </label>
        ))}
      </div>
      <p role="status" className="px-1 text-caption text-muted empty:hidden">
        {state.message}
      </p>
      <button type="submit" disabled={pending} className={`${buttonClass("primary", "cta")} mt-2`}>
        저장
      </button>
      {asking !== null && (
        <Confirm
          title={`${name} 다시 읽기를 열까요?`}
          consequence="처리방침 시행일(2027-01-04) 전에는 시험용 요금제(프로)만 엽니다"
          confirmLabel="열기"
          destructive={false}
          onConfirm={() => {
            setAsking(null);
            startTransition(() => {
              action(asking);
            });
          }}
          close={() => {
            setAsking(null);
          }}
        />
      )}
    </form>
  );
}

/**
 * The model that reads photos again. A sign-in older than 10 minutes is asked again, and a model
 * without a price takes one in the form under it first.
 */
export function RereadModelForm({ current }: { current: RereadModel }) {
  const [state, action, pending] = useActionState<RereadModelState, FormData>(setRereadModel, {
    message: null,
    reauth: false,
    unpriced: null,
  });
  const [signedOut, signOutAction, signingOut] = useActionState<SignOutState>(signOut, {
    error: null,
  });
  // The model typed stays after a refusal, though React resets a form its action ran.
  const [provider, setProvider] = useState<string>(current.provider);
  const [model, setModel] = useState(current.model);
  const unpriced =
    state.unpriced ??
    (current.priced ? null : { provider: current.provider, model: current.model });
  return (
    <div className="flex flex-col gap-section-gap">
      <form action={action} aria-label="다시 읽는 모델" className="flex flex-col gap-3 pt-2">
        <div className={group}>
          <label className={formLine}>
            <span className="text-body">제공자</span>
            <select
              name="provider"
              value={provider}
              onChange={(event) => {
                setProvider(event.target.value);
              }}
              className={`${field} ${formInput}`}
            >
              {Object.entries(providerLabels).map(([value, label]) => (
                <option key={value} value={value}>
                  {label}
                </option>
              ))}
            </select>
          </label>
          <label className={formLine}>
            <span className="shrink-0 text-body">모델 ID</span>
            <input
              name="model"
              value={model}
              required
              onChange={(event) => {
                setModel(event.target.value);
              }}
              className={`${field} ${formInput} flex-1`}
            />
          </label>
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
        <button
          type="submit"
          disabled={pending}
          className={`${buttonClass("primary", "cta")} mt-2`}
        >
          모델 저장
        </button>
      </form>
      {unpriced !== null && (
        <ModelPriceForm
          key={`${unpriced.provider}:${unpriced.model}`}
          provider={unpriced.provider}
          model={unpriced.model}
          price={null}
        />
      )}
    </div>
  );
}
