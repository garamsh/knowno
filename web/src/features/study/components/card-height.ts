/**
 * The height of each of the study screen's two card places, and of their placeholders: a third
 * of the screen, from 208 to 300 px, so 모른다 and 안다 stay on screen under the current card
 * whatever it holds (ADR 0123). A module without `'use client'`, so the server-rendered skeleton
 * reads the same value.
 */
export const cardHeight = "h-[32dvh] max-h-75 min-h-52";

/**
 * [cardHeight] while the coach's caption stands between the cards and the answer buttons it names:
 * half of what the screen has left beside the bar, the caption, the answers and the last step's
 * "마지막 응답 바꾸기", so each control a step names is on screen.
 */
export const coachedCardHeight = "h-[calc((100dvh-31rem)/2)] max-h-75 min-h-36";
