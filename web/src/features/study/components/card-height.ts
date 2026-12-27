/**
 * The heights of the study screen's two card places, and of their placeholders: the previous card's
 * and the current one's, 250 and 270 px on a tall screen and shrinking with a shorter one in the
 * same shares, so 모른다 and 안다 stay on screen under the current card whatever it holds (ADR 0123,
 * ADR 0339). A module without `'use client'`, so the server-rendered skeleton reads the same values.
 */
export const previousHeight = "h-[31dvh] max-h-62.5 min-h-50";
export const currentHeight = "h-[33.5dvh] max-h-67.5 min-h-54";
