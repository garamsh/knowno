import type { ReactNode } from "react";

import { Mascot } from "@/design/brand";

/**
 * A picture of the intro page, read as [label] and nothing inside it. Its colours are the theme's
 * tokens, so it follows the dark theme; its words are drawn in it and grow with it.
 */
function Scene({
  label,
  viewBox,
  children,
}: {
  label: string;
  viewBox: string;
  children: ReactNode;
}) {
  return (
    <svg
      role="img"
      aria-label={label}
      viewBox={viewBox}
      className="h-auto w-full overflow-visible font-extrabold tracking-[-0.02em]"
    >
      {children}
    </svg>
  );
}

/** 말랑이 in one of the still drawings `make brand` writes for these scenes, [size] across. */
function Character({
  drawing,
  x,
  y,
  size,
}: {
  drawing: "looking" | "smiling";
  x: number;
  y: number;
  size: number;
}) {
  return <image href={`/brand/knowno-${drawing}.svg`} x={x} y={y} width={size} height={size} />;
}

/** The shadow something stands on, centred at ([x], [y]): darker than the page in either theme. */
function Shadow({ x, y, across }: { x: number; y: number; across: number }) {
  return <ellipse cx={x} cy={y} rx={across} ry={18} className="fill-brand-tint dark:fill-ground" />;
}

const papers = {
  amber: "fill-tint-amber",
  green: "fill-tint-green",
  pink: "fill-tint-red",
} as const;

/** A small card centred at ([x], [y]): a word over its meaning on coloured paper. */
function Slip({
  x,
  y,
  angle,
  paper,
  word,
  meaning,
}: {
  x: number;
  y: number;
  angle: number;
  paper: keyof typeof papers;
  word: string;
  meaning: string;
}) {
  return (
    <g transform={`translate(${String(x)} ${String(y)}) rotate(${String(angle)})`}>
      <rect x={-108} y={-72} width={216} height={144} rx={14} className={papers[paper]} />
      <g textAnchor="middle" className="fill-ink">
        <text fontSize={38}>{word}</text>
        <text y={40} fontSize={26} className="font-medium">
          {meaning}
        </text>
      </g>
    </g>
  );
}

/** The words over the mascot on the hero, each in a colour that reads on it in either theme. */
const recalled = [
  {
    word: "abundant",
    x: 372,
    y: 236,
    size: 76,
    angle: -5,
    fill: "fill-(--intro-amber)",
  },
  { word: "1446년", x: 790, y: 170, size: 86, angle: 5, fill: "fill-on-hero" },
  { word: "Gracias", x: 884, y: 372, size: 56, angle: 7, fill: "fill-tint-green dark:fill-know" },
  {
    word: "광합성",
    x: 196,
    y: 398,
    size: 54,
    angle: -7,
    fill: "fill-tint-red dark:fill-dont-know-text",
  },
  { word: "H₂O", x: 560, y: 70, size: 50, angle: -2, fill: "fill-on-hero-edge" },
] as const;

/** The mascot thinking of what was memorised: the brand's own, which blinks and breathes. */
export function RecallScene() {
  return (
    <div role="img" aria-label="외운 말들을 떠올리는 말랑이" className="relative">
      <svg
        aria-hidden
        viewBox="0 0 1060 1000"
        className="h-auto w-full font-extrabold tracking-[-0.02em]"
      >
        {recalled.map(({ word, x, y, size, angle, fill }) => (
          <text
            key={word}
            transform={`translate(${String(x)} ${String(y)}) rotate(${String(angle)})`}
            textAnchor="middle"
            fontSize={size}
            className={fill}
          >
            {word}
          </text>
        ))}
      </svg>
      <Mascot expression="thinking" className="absolute top-[30%] left-[14.2%] h-auto w-[83%]" />
    </div>
  );
}

const pages = [
  { x: 52, words: ["abundant", "vague", "sustain", "reluctant"] },
  { x: 238, words: ["endure", "conceal", "gradual", "inevitable"] },
] as const;

/** The mascot photographing a word book, and the cards the photo became. */
export function PhotoScene() {
  return (
    <Scene
      label="단어장을 사진기로 찍는 말랑이와, 사진에서 나온 단어 카드 세 장"
      viewBox="0 40 1060 780"
    >
      <Shadow x={806} y={802} across={250} />
      <Shadow x={212} y={752} across={220} />
      <g transform="translate(0 420) rotate(-4)">
        <path
          d="M10 26Q110 -4 212 30Q314 -4 414 26V322Q314 292 212 326Q110 292 10 322Z"
          className="fill-primary-edge"
        />
        <path
          d="M26 22Q120 -8 212 24V310Q120 280 26 308ZM212 24Q304 -8 398 22V308Q304 280 212 310Z"
          className="fill-raised stroke-outline"
          strokeWidth={2}
        />
        {pages.map(({ x, words }) =>
          words.map((word, line) => (
            <g key={word} transform={`translate(${String(x)} ${String(96 + line * 56)})`}>
              <text fontSize={25} className="fill-ink">
                {word}
              </text>
              <path d="M0 16h136" className="stroke-hairline" strokeWidth={3} />
            </g>
          )),
        )}
      </g>
      <Character drawing="looking" x={520} y={262} size={573} />
      <g transform="translate(462 512)">
        <rect x={-10} y={26} width={48} height={94} rx={16} className="fill-primary-edge" />
        <rect x={62} y={-22} width={66} height={34} rx={10} className="fill-primary-edge" />
        <rect x={30} width={190} height={146} rx={26} className="fill-primary" />
        <rect x={30} y={58} width={190} height={20} className="fill-tint-amber" />
        <circle cx={188} cy={30} r={11} className="fill-on-primary" />
      </g>
      {/* Its hand on the camera, in the colours of the drawing it belongs to. */}
      <ellipse
        cx={650}
        cy={626}
        rx={46}
        ry={36}
        transform="rotate(-18 650 626)"
        fill="#FB7262"
        stroke="#E8513F"
        strokeWidth={9}
      />
      <Slip x={330} y={250} angle={-5} paper="pink" word="conceal" meaning="숨기다" />
      <Slip x={580} y={150} angle={-1} paper="green" word="endure" meaning="견디다" />
      <Slip x={840} y={160} angle={4} paper="amber" word="vague" meaning="모호한" />
    </Scene>
  );
}

/** The days one card comes back on: each gap wider than the one before. */
const reviewDays = new Set([2, 4, 9, 19]);
const days = Array.from({ length: 28 }, (_, index) => ({
  day: index + 1,
  x: 106 + (index % 7) * 92,
  y: 236 + Math.floor(index / 7) * 92,
}));

/** The mascot by a month whose review days grow further apart. */
export function ReviewDaysScene() {
  return (
    <Scene label="달력 앞에 선 말랑이. 복습하는 날의 간격이 점점 넓어집니다" viewBox="0 0 1060 780">
      <Shadow x={806} y={762} across={250} />
      <rect
        x={20}
        y={70}
        width={730}
        height={516}
        rx={28}
        className="fill-raised stroke-outline"
        strokeWidth={4}
      />
      <path d="M20 160V98a28 28 0 0 1 28 -28H722a28 28 0 0 1 28 28V160Z" className="fill-hero" />
      <path
        d="M190 40v62M580 40v62"
        className="stroke-ink"
        strokeWidth={18}
        strokeLinecap="round"
      />
      <g textAnchor="middle">
        <text x={385} y={130} fontSize={38} className="fill-on-hero">
          복습하는 날
        </text>
        {days.map(({ day, x, y }) => (
          <g key={day}>
            {reviewDays.has(day) && (
              <circle cx={x} cy={y - 12} r={38} className="fill-today-mark" />
            )}
            <text
              x={x}
              y={y}
              fontSize={34}
              className={
                reviewDays.has(day) ? "fill-ink dark:fill-on-ink" : "fill-ink-2 font-medium"
              }
            >
              {day}
            </text>
          </g>
        ))}
      </g>
      <Character drawing="smiling" x={560} y={262} size={512} />
    </Scene>
  );
}

/** The mascot smiling under the page's last way in, cut off by the section's foot; it says nothing. */
export function SmilingFoot() {
  return (
    <svg aria-hidden viewBox="0 0 1024 640" className="h-auto w-full">
      <Character drawing="smiling" x={0} y={0} size={1024} />
    </svg>
  );
}
