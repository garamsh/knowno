/** Why a card is reported, as the server takes it and the phone words it. */
export const reportReasons = [
  ["inappropriate", "부적절한 내용"],
  ["sexual", "미성년자·성적인 내용"],
  ["spam", "스팸"],
  ["copyright", "저작권 침해"],
  ["other", "기타"],
] as const;

export function isReportReason(value: string): boolean {
  return reportReasons.some(([reason]) => reason === value);
}
