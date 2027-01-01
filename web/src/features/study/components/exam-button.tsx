import { plants } from "@/design/home-grass-drawings";

/**
 * The button that opens 시험 모드, on 하루 학습 시간: its name over [line], beside a calendar on 홈's
 * meadow that shows [day], the exam's, or a marked day while none is set. Without [plus] "플러스"
 * stands beside the name. Where the button is narrow for its text, the words take the drawing's
 * room.
 */
export function ExamButton({
  line,
  day,
  plus,
  onClick,
}: {
  line: string;
  day?: number;
  plus: boolean;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      aria-haspopup="dialog"
      onClick={onClick}
      className="pressable @container relative mb-edge-row flex min-h-18.5 w-full cursor-pointer overflow-hidden rounded-row bg-brand-tint text-left [--edge-colour:var(--color-line-on-tint)] [--edge:var(--spacing-edge-row)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink low:min-h-15.5 dark:[--edge-colour:var(--color-edge)]"
    >
      <Scene day={day} />
      <span className="relative flex min-w-0 flex-1 flex-col justify-center py-3 pr-28 pl-4 break-keep low:py-2 @max-[15rem]:pr-4">
        <span className="flex flex-wrap items-center gap-x-2 gap-y-1">
          <span className="text-headline leading-6.5 text-ink">시험 모드</span>
          {!plus && (
            <span className="rounded-badge bg-surface px-2 py-0.5 text-caption font-bold text-accent">
              플러스
            </span>
          )}
        </span>
        <span className="text-caption text-ink-2">{line}</span>
      </span>
    </button>
  );
}

/** 홈's hill at the button's right foot with its plants, and the calendar that stands on it. */
function Scene({ day }: { day: number | undefined }) {
  return (
    <svg
      aria-hidden
      width="150"
      height="60"
      viewBox="-150 -60 150 60"
      className="exam-scene pointer-events-none absolute right-0 bottom-0 origin-bottom-right overflow-visible low:scale-84 @max-[18.75rem]:scale-84 @max-[15rem]:hidden"
    >
      <Plant shape="grass-tall" at="translate(-9 -19) scale(0.8)" leaf="grass-2" />
      <Plant shape="grass-low" at="translate(-100 -14) scale(0.7)" leaf="grass-3" />
      <path d="M-150 0C-112 -20 -66 -27 0 -20V0Z" fill="var(--home-meadow-1)" />
      <Calendar day={day} />
      <path d="M-128 0C-92 -13 -46 -14 0 -8V0Z" fill="var(--home-meadow-2)" />
      <Plant shape="grass-low" at="translate(-84 -10) scale(0.8)" leaf="grass-1" />
      <Plant shape="grass-low" at="translate(-42 -11) scale(-0.7 0.7)" leaf="grass-2" />
      <Plant shape="flower-tulip" at="translate(-25 -9)" leaf="grass-1" />
      {/* In the dark the crease's shade is the meadow's own, so the stem is a leaf's. */}
      <path
        d="M-25 -9V-20"
        className="hidden dark:block"
        stroke="var(--home-grass-2)"
        strokeWidth="2.4"
        strokeLinecap="round"
      />
    </svg>
  );
}

function Plant({
  shape,
  at,
  leaf,
}: {
  shape: keyof typeof plants;
  at: string;
  leaf: "grass-1" | "grass-2" | "grass-3";
}) {
  return (
    <g transform={at}>
      {plants[shape].shapes.map(({ role, d, width }) =>
        role === "line" ? (
          <path
            key={d}
            d={d}
            fill="none"
            stroke="var(--home-grass-line)"
            strokeWidth={width}
            strokeLinecap="round"
          />
        ) : (
          <path key={d} d={d} fill={`var(--home-${role === "leaf" ? leaf : "flower-y"})`} />
        ),
      )}
    </g>
  );
}

/** The calendar, drawn about the middle of its foot. */
function Calendar({ day }: { day: number | undefined }) {
  return (
    <g transform="translate(-62 -12) rotate(-5.16)">
      <rect x="-24" y="-42.5" width="48" height="46" rx="10" fill="var(--exam-under)" />
      <rect x="-24" y="-46" width="48" height="46" rx="10" fill="var(--exam-page)" />
      <path d="M-24 -32.5V-36Q-24 -46 -14 -46H14Q24 -46 24 -36V-32.5Z" fill="var(--exam-cover)" />
      <path
        d="M-11 -49V-42M11 -49V-42"
        stroke="var(--exam-ring)"
        strokeWidth="4"
        strokeLinecap="round"
      />
      {day === undefined ? (
        <>
          {[-23.5, -10.5].flatMap((y, row) =>
            [-13, 0, 13].map((x, column) =>
              row === 1 && column === 2 ? null : (
                <rect
                  key={`${String(row)}-${String(column)}`}
                  x={x - 4}
                  y={y - 3.5}
                  width="8"
                  height="7"
                  rx="2.6"
                  fill="var(--exam-blank)"
                />
              ),
            ),
          )}
          <circle cx="13" cy="-10.5" r="6.6" fill="var(--exam-mark)" />
          <path
            d="M10.2 -10.3L12.3 -8.2L16 -12.5"
            fill="none"
            stroke="var(--exam-tick)"
            strokeWidth="1.9"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </>
      ) : (
        <text
          y="-16.5"
          textAnchor="middle"
          dominantBaseline="central"
          fontSize="24"
          className="font-display"
          fill="var(--exam-ink)"
        >
          {day}
        </text>
      )}
    </g>
  );
}
