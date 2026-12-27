/**
 * Cards on one rounded bar, parted by how far they are learned: the mastered in the accent, the
 * learning lighter and the new lightest, a gap between the parts, as the phone's `ProgressBar`
 * draws it. Hidden from screen readers: its caller says the three counts in words, since the light
 * parts alone tell no one (ADR 0318).
 */
export function ProgressBar({
  mastered,
  learning,
  fresh,
}: {
  mastered: number;
  learning: number;
  fresh: number;
}) {
  const parts = [
    { count: mastered, tone: "bg-accent" },
    { count: learning, tone: "bg-progress-learning" },
    { count: fresh, tone: "bg-progress-new" },
  ].filter((part) => part.count > 0);
  return (
    <span aria-hidden className="flex h-2.5 gap-0.5 overflow-hidden rounded-full">
      {parts.map((part) => (
        <span
          key={part.tone}
          className={`min-w-1 basis-0 ${part.tone}`}
          style={{ flexGrow: part.count }}
        />
      ))}
    </span>
  );
}
