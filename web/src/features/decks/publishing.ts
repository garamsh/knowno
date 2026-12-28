/** The longest description a public deck takes, in characters, as the phone's `maxDescriptionLength`. */
export const maxDescriptionLength = 300;

/** What a public note is about, as the server takes it and the phone words it. */
export const subjects = [
  ["english", "영어"],
  ["other_language", "다른 언어"],
  ["science", "과학"],
  ["history_society", "역사와 사회"],
  ["korean", "국어"],
  ["other", "그 밖"],
] as const;

export type Subject = (typeof subjects)[number][0];

/** [value] as a subject, or null when it is none this version knows. */
export function parseSubject(value: unknown): Subject | null {
  return subjects.find(([subject]) => subject === value)?.[0] ?? null;
}

/** How many characters [text] holds, counted as the phone's `runes` counts them: code points. */
export function characters(text: string): number {
  return Array.from(text).length;
}

/**
 * [input] trimmed as a display name, the name shown with the user's public decks, or null when it
 * is not 2 to 20 characters, as the phone's `DisplayName.tryParse`.
 */
export function parseDisplayName(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const trimmed = input.trim();
  const length = characters(trimmed);
  return length >= 2 && length <= 20 ? trimmed : null;
}
