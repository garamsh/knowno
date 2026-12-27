"use server";

import { refresh } from "next/cache";

import { call, failureMessages } from "./action-call";

/**
 * What the reread model's form shows after an attempt; `reauth` asks the admin to sign in again,
 * and `unpriced` names a model to be priced before it can be chosen.
 */
export type RereadModelState = {
  message: string | null;
  reauth: boolean;
  unpriced: { provider: string; model: string } | null;
};

const said = (message: string, reauth = false): RereadModelState => ({
  message,
  reauth,
  unpriced: null,
});

/** Sets the model that reads photos again to the form's `provider` and `model`. */
export async function setRereadModel(
  _previous: RereadModelState,
  form: FormData,
): Promise<RereadModelState> {
  const provider = form.get("provider");
  const value = form.get("model");
  if (typeof provider !== "string" || typeof value !== "string") {
    return said(failureMessages.malformed);
  }
  const model = value.trim();
  const result = await call("admin_set_reread_model", { provider, model });
  if ("failure" in result) return said(failureMessages[result.failure]);
  switch (result.data) {
    case "set":
      refresh();
      return said("다시 읽는 모델을 바꿨어요.");
    case "unchanged":
      return said("지금 모델과 같아요.");
    case "reauth":
      return said("보안을 위해 다시 로그인한 뒤 저장해 주세요.", true);
    case "bad_model":
      return said("이 제공자에 쓸 수 없는 모델 ID예요.");
    case "unpriced":
      return {
        message: "단가가 없는 모델이에요. 아래에서 단가를 저장한 뒤 다시 저장해 주세요.",
        reauth: false,
        unpriced: { provider, model },
      };
    default:
      return said(failureMessages.unreadable);
  }
}
