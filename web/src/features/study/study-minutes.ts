import { maxStudyMinutes, minStudyMinutes, studyMinutesStep } from "./time-goal";

// The daily study time a user picks, as its sheet offers it.

/** What − and + stop at: by 5 up to an hour, by 30 up to three hours, then by the hour. */
const stops: readonly number[] = [
  ...Array.from({ length: 11 }, (_, index) => minStudyMinutes + index * studyMinutesStep),
  ...[90, 120, 150, 180],
  ...Array.from({ length: 21 }, (_, index) => (index + 4) * 60),
];

/** The stop after [minutes] going [by], or [minutes] where there is none. */
export function nextStop(minutes: number, by: 1 | -1): number {
  const next = by > 0 ? stops.find((stop) => stop > minutes) : stops.findLast((s) => s < minutes);
  return next ?? minutes;
}

/** The time nearest [minutes] that can be kept. */
export function nearestStudyMinutes(minutes: number): number {
  const stepped = Math.round(minutes / studyMinutesStep) * studyMinutesStep;
  return Math.max(minStudyMinutes, Math.min(maxStudyMinutes, stepped));
}

/** [minutes] in words: "10분", "1시간", "1시간 30분". */
export function studyMinutesWords(minutes: number): string {
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return [hours > 0 && `${String(hours)}시간`, (rest > 0 || hours === 0) && `${String(rest)}분`]
    .filter(Boolean)
    .join(" ");
}
