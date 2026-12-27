/**
 * The heights of the study screen's two card places, and of their placeholders: the previous card's
 * and the current one's, 250 and 270 px on a tall screen and shrinking with a shorter one in the
 * same shares, so 모른다 and 안다 stay on screen under the current card whatever it holds (ADR 0123,
 * ADR 0339). A module without `'use client'`, so the server-rendered skeleton reads the same values.
 */
export const previousHeight = "h-[31dvh] max-h-62.5 min-h-50";
export const currentHeight = "h-[33.5dvh] max-h-67.5 min-h-54";

/**
 * Both heights while the coach's caption stands between the cards and the answer buttons it names:
 * half of what the screen has left beside the bar, the caption, the answers and the last step's
 * "마지막 응답 바꾸기", so each control a step names is on screen.
 */
export const coachedHeight = "h-[calc((100dvh-31rem)/2)] max-h-62.5 min-h-36";
