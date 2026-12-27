import { Section } from "@/design/section";

import { formatTime } from "../format";
import { labelOf, planLabels, providerLabels } from "../labels";
import type { RereadSettings as Settings } from "../read-rereads";
import { group, row } from "./admin-section";
import { RereadModelForm, RereadTermsForm } from "./reread-forms";
import { SheetButton } from "./sheet-button";

const limitLabel = (every: string, limit: number | null) =>
  `${every} ${limit === null ? "제한 없음" : `${limit.toLocaleString("ko-KR")}번`}`;

/**
 * 다시 읽기, under the plans' table: each plan open or closed with its limits, and the one model
 * that reads photos again, each changed in the shared sheet.
 */
export function RereadSettings({ settings, timeZone }: { settings: Settings; timeZone: string }) {
  const setBy = (email: string | null, at: number) =>
    email === null ? null : `${formatTime(at, timeZone)} · ${email}`;
  const { model } = settings;
  return (
    <Section label="다시 읽기">
      <ul aria-label="다시 읽기 설정" className={group}>
        {settings.terms.map((terms) => {
          const name = planLabels[terms.plan] ?? terms.plan;
          const by = setBy(terms.setByEmail, terms.setAt);
          return (
            <li key={terms.plan} className={`${row} flex-row items-center justify-between gap-3`}>
              <div className="flex min-w-0 flex-col">
                <span className="text-body break-words">
                  {name} · {terms.open ? "열림" : "닫힘"} · {limitLabel("한 달", terms.monthLimit)}{" "}
                  · {limitLabel("하루", terms.dayLimit)}
                </span>
                {by !== null && <span className="text-caption text-muted">{by}</span>}
              </div>
              <SheetButton label="바꾸기" title={`${name} 다시 읽기`}>
                <RereadTermsForm name={name} terms={terms} />
              </SheetButton>
            </li>
          );
        })}
        <li className={`${row} flex-row items-center justify-between gap-3`}>
          <div className="flex min-w-0 flex-col">
            <span className="text-body break-words">
              모델 · {labelOf(providerLabels, model.provider)} · {model.model}
              {model.priced ? "" : " · 단가 없음"}
            </span>
            {setBy(model.setByEmail, model.setAt) !== null && (
              <span className="text-caption text-muted">
                {setBy(model.setByEmail, model.setAt)}
              </span>
            )}
          </div>
          <SheetButton label="모델 바꾸기" title="다시 읽는 모델">
            <RereadModelForm current={model} />
          </SheetButton>
        </li>
      </ul>
    </Section>
  );
}
