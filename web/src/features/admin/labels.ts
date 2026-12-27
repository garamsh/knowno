/** What a report's reason reads as, a note's or a made card's, in the app's words (`app_ko.arb`'s `report*`). */
export const reasonLabels: Record<string, string> = {
  inappropriate: "부적절한 내용",
  sexual: "성적인 내용, 아동 안전",
  spam: "스팸",
  wrong: "틀린 내용",
  copyright: "저작권 침해",
  other: "기타",
};

/** What each recorded admin action reads as in the log; an action this version does not know shows its name. */
export const actionLabels: Record<string, string> = {
  hide_deck: "노트 숨기기",
  unhide_deck: "노트 숨김 해제",
  unpublish_deck: "노트 비공개로 전환",
  dismiss_reports: "신고 정리",
  allow_deck: "검토 중인 노트 공개 허용",
  keep_deck_hidden: "검토 중인 노트 숨김 유지",
  add_screening_term: "금칙어 추가",
  remove_screening_term: "금칙어 삭제",
  grant_admin: "관리자 지정",
  revoke_admin: "관리자 해제",
  set_plan: "요금제 설정",
  create_plan_version: "요금제 새 버전",
  grant_plan: "요금제 지정",
  revoke_plan: "무료로 되돌리기",
  give_gift: "선물 지급",
  revoke_gift: "선물 거두기",
  safety_cap_reached: "하루 한도 도달",
  grant_unlimited: "무제한 지정",
  revoke_unlimited: "무제한 해제",
  suspend_user: "이용 정지",
  unsuspend_user: "정지 해제",
  mark_test_account: "시험 계정 표시",
  unmark_test_account: "시험 계정 표시 해제",
  set_model_price: "말랑이 단가 저장",
  remove_deck: "공유에서 영구 삭제",
  save_prompt: "프롬프트 저장",
  activate_prompt: "프롬프트 적용",
  test_prompt: "프롬프트 시험 시작",
  clear_test_prompt: "프롬프트 시험 끝",
  set_provider_key: "AI 제공자 키 저장",
  remove_provider_key: "AI 제공자 키 삭제",
  save_ai_configuration: "AI 설정 시험으로 저장",
  activate_ai_configuration: "AI 설정 적용",
  clear_ai_test: "AI 설정 시험 끝",
  save_assistant_configuration: "말랑이 설정 시험으로 저장",
  activate_assistant_configuration: "말랑이 설정 적용",
  clear_assistant_test: "말랑이 설정 시험 끝",
  save_assistant_prompt: "말랑이 프롬프트 저장",
  set_assistant_token_budget: "말랑이 하루 토큰 예산",
  set_reread_terms: "다시 읽기 설정",
  set_reread_model: "다시 읽는 모델 바꾸기",
  save_card_form_skill: "카드 형식 스킬 시험으로 저장",
  activate_card_form_skill: "카드 형식 스킬 적용",
  clear_card_form_skill_test: "카드 형식 스킬 시험 끝",
  set_card_markup: "카드 마크업 스위치",
  set_store_secret: "스토어 비밀값 저장",
  clear_store_secret: "스토어 비밀값 삭제",
  store_grant_plan: "스토어 구독 시작",
  store_change_plan: "스토어 구독 변경",
  store_end_plan: "스토어 구독 끝",
  ai_hide_deck: "AI가 노트 숨김",
  ai_dismiss_reports: "AI가 신고 정리",
  undo_triage_action: "AI가 한 일 되돌리기",
  recheck_triage_action: "AI가 한 일 다시 확인",
  resolve_triage_appeal: "이의 신청 처리",
  set_triage_settings: "신고 AI 설정 바꾸기",
  resume_triage: "신고 AI 다시 켜기",
  save_triage_configuration: "신고 AI 구성 시험으로 저장",
  activate_triage_configuration: "신고 AI 구성 적용",
  clear_triage_test: "신고 AI 구성 시험 끝",
};

/** The card forms a skill is written for, in the order the assistant lists them (ADR 0197). */
export const cardForms = ["text", "senses", "cloze", "table", "image", "mixed"] as const;

/** A card form of a skill. */
export type CardForm = (typeof cardForms)[number];

/** Each card form's name, the chat's words for it. */
export const cardFormLabels: Record<CardForm, string> = {
  text: "글",
  senses: "단어",
  cloze: "빈칸 문장",
  table: "표",
  image: "사진",
  mixed: "섞어서",
};

/** [value], which crossed the network or an address, as a card form; null otherwise. */
export function parseCardForm(value: unknown): CardForm | null {
  return cardForms.find((form) => form === value) ?? null;
}

/** Each AI provider's name (ADR 0162). */
export const providerLabels: Record<string, string> = {
  openrouter: "OpenRouter",
  openai: "OpenAI",
  anthropic: "Anthropic",
};

/** Each way of signing in, as a user's account names it; another shows its name. */
export const signInLabels: Record<string, string> = {
  google: "Google",
  apple: "Apple",
  kakao: "카카오",
  email: "이메일",
};

/** What each kind of failed model call reads as. */
/** The scheduled jobs by the names `cron.job` holds, each by what it does. */
export const jobNames: Record<string, string> = {
  "purge-assistant-jobs": "지난 말랑이 사진 작업 지우기",
  "purge-tombstones": "지운 항목 정리",
  "sweep-assistant-jobs": "멈춘 말랑이 사진 작업 잇기",
  "sweep-assistant-unread-photos": "안 읽은 말랑이 사진 정리",
  "sweep-deck-screening": "공개 노트 점검",
  "sweep-report-triage": "신고 AI 판단",
};

export const failureKinds: Record<string, string> = {
  photo_invalid_output: "사진 읽기: 답 형식이 맞지 않음",
  photo_model_error: "사진 읽기: 모델 오류",
  photo_unrecorded: "사진 읽기: 결과 기록 없음",
  assistant_depth_limit: "말랑이: 도구 호출 한도 초과",
  assistant_time_limit: "말랑이: 시간 초과",
  assistant_model_error: "말랑이: 모델 오류",
  assistant_cut: "말랑이: 답이 끊김",
  assistant_unrecorded: "말랑이: 결과 기록 없음",
  photo_read_cut: "말랑이 사진 읽기: 답이 끊김",
  photo_read_model_error: "말랑이 사진 읽기: 모델 오류",
  photo_read_time_limit: "말랑이 사진 읽기: 시간 초과",
  photo_read_unreadable: "말랑이 사진 읽기: 읽을 수 없는 답",
  photo_read_unrecorded: "말랑이 사진 읽기: 결과 기록 없음",
};

/** Each reasoning effort of the assistant's model (ADR 0190). */
export const effortLabels: Record<string, string> = {
  none: "없음",
  low: "낮음",
  medium: "보통",
  high: "높음",
};

/**
 * Each plan's name in the admin area. 스페셜 has no photo limit (ADR 0177); log entries before ADR
 * 0097 name by it the plan Max replaced.
 */
export const planLabels: Record<string, string> = {
  free: "무료",
  pro: "플러스",
  max: "프로",
  special: "스페셜",
};

/**
 * A version's terms in words, as "한 달 10장", "하루 100장", "무제한 (하루 1000장까지)" or
 * 스페셜's "제한 없음".
 */
export function termsLabel(quota: string, amount: number | null): string {
  switch (quota) {
    case "monthly":
      return `한 달 ${String(amount)}장`;
    case "daily":
      return `하루 ${String(amount)}장`;
    case "unlimited":
      return `무제한 (하루 ${String(amount)}장까지)`;
    case "none":
      return "제한 없음";
    default:
      return amount === null ? quota : `${quota} ${String(amount)}장`;
  }
}

/** A daily token budget in words, as "하루 200,000토큰", or "제한 없음" for none. */
export function tokenBudgetLabel(tokens: unknown): string {
  return typeof tokens === "number" ? `하루 ${tokens.toLocaleString("ko-KR")}토큰` : "제한 없음";
}

/** [labels]' word for [key], or [key] itself when it has none. */
export function labelOf(labels: Record<string, string>, key: string): string {
  return labels[key] ?? key;
}

/** What a screening finding's category reads as to an admin. */
export const findingLabels: Record<string, string> = {
  resident_number: "주민등록번호",
  account: "계좌번호",
  phone: "전화번호",
  link: "링크",
  kakao_id: "메신저 아이디",
  contact: "연락처 안내",
  repeat: "반복된 문구",
  term: "금칙어",
};

/** Where a finding is, as the note names it. */
export const placeLabels: Record<string, string> = {
  name: "노트 이름",
  description: "설명",
  front: "카드 앞면",
  back: "카드 뒷면",
};

/** Why a note is held for an admin, in the words the queue gives. */
export const holdLabels: Record<string, string> = {
  reports: "신고가 쌓여 자동으로 숨겼어요",
  admin: "운영자가 보류했어요",
  ai: "자동 검토가 사람의 확인을 요청했어요",
};

/** What the triage model's verdict on a reported note reads as to an admin. */
export const triageCategoryLabels: Record<string, string> = {
  spam: "스팸",
  ad: "광고",
  inappropriate: "부적절한 내용",
  copyright: "저작권 침해",
  severe: "심각한 위반",
  other: "기타",
  ok: "문제없음",
  unjudged: "판단하지 못함",
};

/** What the AI did to a note, as the log of its actions names it. */
export const triageActionLabels: Record<string, string> = {
  hide: "숨김",
  dismiss: "신고 정리",
};

/** What the triage's two modes read as. */
export const triageModeLabels: Record<string, string> = {
  judge_only: "판단만 하기",
  acting: "직접 처리하기",
};
