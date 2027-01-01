import Link from "next/link";

import { shortTime } from "../format";
import { giftLabel } from "../gift-terms";
import {
  actionLabels,
  cardFormLabels,
  labelOf,
  planLabels,
  providerLabels,
  termsLabel,
  tokenBudgetLabel,
} from "../labels";
import type { AuditEntry } from "../read-admin";
import { Empty } from "./admin-section";
import { AdminTable, cellClass, rowClass } from "./admin-table";

/** What an entry acted on: the deck's name or the user's email it recorded, linked where it can be opened. */
export function Target({ entry }: { entry: AuditEntry }) {
  const name = entry.detail.name;
  const email = entry.detail.email;
  const words =
    typeof name === "string"
      ? name
      : // Empty once the account is deleted; its id says which it was.
        typeof email === "string" && email !== ""
        ? email
        : entry.targetKind === "plan"
          ? labelOf(planLabels, entry.targetId)
          : entry.targetKind === "prompt" || entry.targetKind === "assistant_prompt"
            ? `버전 ${entry.targetId}`
            : entry.targetKind === "provider"
              ? labelOf(providerLabels, entry.targetId)
              : entry.targetKind === "card_form"
                ? labelOf(cardFormLabels, entry.targetId)
                : entry.targetKind === "model_price"
                  ? entry.targetId.slice(entry.targetId.indexOf(":") + 1)
                  : entry.targetKind === "reread_model"
                    ? "다시 읽는 모델"
                    : entry.targetKind === "switch" && entry.targetId === "card_markup"
                      ? "카드 마크업"
                      : entry.targetId;
  const href =
    entry.targetKind === "deck"
      ? `/decks/${entry.targetId}`
      : entry.targetKind === "user"
        ? `/users/${entry.targetId}`
        : entry.targetKind === "reread_model" ||
            (entry.targetKind === "plan" &&
              (entry.action.endsWith("_plan_version") || entry.action === "set_reread_terms"))
          ? "/plans"
          : entry.targetKind === "plan"
            ? `${entry.action.includes("assistant") ? "/assistant" : "/ai"}?${new URLSearchParams({ plan: entry.targetId }).toString()}`
            : entry.targetKind === "provider"
              ? "/keys"
              : entry.targetKind === "prompt"
                ? "/ai?view=prompts"
                : entry.targetKind === "assistant_prompt" || entry.targetKind === "model_price"
                  ? "/assistant"
                  : entry.targetKind === "card_form"
                    ? `/assistant?${new URLSearchParams({ skill: entry.targetId }).toString()}`
                    : entry.targetKind === "switch"
                      ? "/assistant"
                      : null;
  return href === null ? (
    <span>{words}</span>
  ) : (
    <Link
      href={href}
      className="underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-ink"
    >
      {words}
    </Link>
  );
}

/** What an entry changed, beside its target: its count, reason, plan, terms or configuration. */
export function detailOf({ detail }: AuditEntry): string {
  const { reports, reason, plan, model, daily_limit, quota, amount, provider, enabled } = detail;
  const said: string[] = [];
  if (typeof reports === "number") said.push(`${String(reports)}건`);
  if (typeof reason === "string") said.push(reason);
  if (typeof plan === "string") said.push(labelOf(planLabels, plan));
  if (typeof model === "string" && typeof daily_limit === "number") {
    said.push(model, `하루 ${String(daily_limit)}장`);
  }
  if (typeof quota === "string" && typeof amount === "number") {
    if (typeof model === "string") said.push(model);
    said.push(termsLabel(quota, amount));
  }
  if (typeof provider === "string" && typeof model === "string") {
    said.push(labelOf(providerLabels, provider), model);
  }
  if ("daily_tokens" in detail) said.push(tokenBudgetLabel(detail.daily_tokens));
  if (typeof enabled === "boolean") said.push(enabled ? "켜기" : "끄기");
  const { kind, cap } = detail;
  if ((kind === "plus" || kind === "photos") && typeof amount === "number") {
    said.unshift(giftLabel(kind, amount));
  }
  if (typeof cap === "number") {
    said.push(kind === "photos" ? `사진 ${cap.toLocaleString("ko-KR")}장` : tokenBudgetLabel(cap));
  }
  if (detail.applies_to_all === true) said.push("기존 사용자도 적용");
  const { input_usd, cache_read_usd, output_usd, search_usd } = detail;
  if (typeof input_usd === "number" && typeof output_usd === "number") {
    said.push(`입력 $${String(input_usd)}`, `출력 $${String(output_usd)}`);
  }
  if (typeof cache_read_usd === "number") said.push(`캐시 읽기 $${String(cache_read_usd)}`);
  if (typeof search_usd === "number") said.push(`검색 $${String(search_usd)}`);
  return said.join(" · ");
}

/** The audit log, newest first: when, what, on what, and who. */
export function AuditLog({ entries, timeZone }: { entries: AuditEntry[]; timeZone: string }) {
  if (entries.length === 0) {
    return <Empty>기록된 작업이 없어요. 관리자가 작업하면 여기에 남아요.</Empty>;
  }
  return (
    <AdminTable
      label="작업 기록"
      head={[
        { label: "시각", width: "128px" },
        { label: "작업", width: "17%" },
        { label: "대상", width: "24%" },
        { label: "내용" },
        { label: "관리자", width: "18%" },
      ]}
    >
      {entries.map((entry) => (
        <tr key={entry.id} className={rowClass()}>
          <td className={`${cellClass()} whitespace-nowrap text-muted`}>
            {shortTime(entry.at, timeZone)}
          </td>
          <td className={cellClass({ lead: true })}>{labelOf(actionLabels, entry.action)}</td>
          <td className={`${cellClass()} break-words`}>
            <Target entry={entry} />
          </td>
          <td className={`${cellClass()} break-words text-muted`}>{detailOf(entry)}</td>
          <td className={`${cellClass()} break-all text-muted`}>{entry.adminEmail}</td>
        </tr>
      ))}
    </AdminTable>
  );
}
