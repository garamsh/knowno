"use server";

import { refresh } from "next/cache";

import { call, failureMessages } from "./action-call";
import type { AiFormState } from "./ai-settings";

const badPrice: AiFormState = {
  message: "단가는 0에서 10,000 사이의 숫자로 적어 주세요.",
  reauth: false,
};

/** What the form says for each word `admin_set_model_price` answers. */
const outcomes: Record<string, AiFormState> = {
  saved: { message: "단가를 저장했어요.", reauth: false },
  unchanged: { message: "지금 단가와 같아요.", reauth: false },
  reauth: { message: "보안을 위해 다시 로그인한 뒤 저장해 주세요.", reauth: true },
  bad_model: { message: failureMessages.malformed, reauth: false },
  bad_price: badPrice,
};

/** The form's [name] as a price, or null when it is empty or no number. */
function price(form: FormData, name: string): number | null {
  const value = form.get(name);
  return typeof value === "string" && value.trim() !== "" && Number.isFinite(Number(value))
    ? Number(value)
    : null;
}

/** Saves the price of the form's `provider` and `model`, which holds from now on. */
export async function setModelPrice(_previous: AiFormState, form: FormData): Promise<AiFormState> {
  const provider = form.get("provider");
  const model = form.get("model");
  if (typeof provider !== "string" || typeof model !== "string") {
    return { message: failureMessages.malformed, reauth: false };
  }
  const [input, output, search, cacheRead] = ["input", "output", "search", "cacheRead"].map(
    (name) => price(form, name),
  );
  if (input == null || output == null || search == null || cacheRead == null) {
    return badPrice;
  }
  const result = await call("admin_set_model_price", {
    provider,
    model,
    input_usd: input,
    output_usd: output,
    search_usd: search,
    cache_read_usd: cacheRead,
  });
  if ("failure" in result) return { message: failureMessages[result.failure], reauth: false };
  const outcome = typeof result.data === "string" ? outcomes[result.data] : undefined;
  if (outcome === undefined) return { message: failureMessages.unreadable, reauth: false };
  if (result.data === "saved") refresh();
  return outcome;
}
