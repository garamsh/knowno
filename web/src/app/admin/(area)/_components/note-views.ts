import type { NoteView } from "@/features/admin";

/**
 * A view of 신고 or 공개 노트: one of the lists, 검토 중 (the held notes), 금칙어 (the banned
 * words), 신고된 카드 (the reports of cards a model
 * made), 처리한 것 (what the AI did, with its sample and appeals) or AI 설정 (the triage's
 * switches, ADR 0244).
 */
export type Tab = NoteView | "cards" | "held" | "terms" | "triage" | "triage-settings";

/** The page a view is on. */
export type NoteSection = "reports" | "decks";

export const noteViews: readonly {
  view: Tab;
  section: NoteSection;
  label: string;
  empty: string;
}[] = [
  {
    view: "reported",
    section: "reports",
    label: "신고된 노트",
    empty: "처리할 신고가 없어요. 새 신고가 들어오면 여기에 보여요.",
  },
  {
    view: "cards",
    section: "reports",
    label: "신고된 카드",
    empty: "신고된 카드가 없어요. AI로 만든 카드의 신고가 들어오면 여기에 보여요.",
  },
  {
    view: "held",
    section: "reports",
    label: "검토 중",
    empty: "검토 중인 노트가 없어요. 공개 전 점검에서 걸린 노트가 여기에 보여요.",
  },
  { view: "triage", section: "reports", label: "AI가 처리한 것", empty: "" },
  { view: "triage-settings", section: "reports", label: "신고 AI 설정", empty: "" },
  {
    view: "public",
    section: "decks",
    label: "모든 공개 노트",
    empty: "공개된 노트가 없어요. 사용자가 노트를 공개하면 여기에 보여요.",
  },
  { view: "hidden", section: "decks", label: "숨긴 노트", empty: "숨긴 노트가 없어요." },
  { view: "terms", section: "decks", label: "금칙어", empty: "" },
];

/** The first view of each page, which its bare address shows. */
export const firstViews: Record<NoteSection, Tab> = { reports: "reported", decks: "public" };
