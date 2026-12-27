import { iconDrawings, oneColourDrawings, type AppGlyph } from "./icon-drawings";

/**
 * The icon [name], sized by [className], in its own colours, or with [oneColour] in the text's alone. A tool icon,
 * which has no colours of its own, is always in the text's.
 *
 * Hidden from screen readers: the control it sits in carries the name. `reading` turns about its centre, and holds
 * still under reduced motion.
 */
export function AppIcon({
  name,
  className = "size-6",
  oneColour = false,
}: {
  name: AppGlyph;
  className?: string;
  oneColour?: boolean;
}) {
  const shapes = (oneColour && oneColourDrawings[name]) || iconDrawings[name];
  return (
    <svg
      aria-hidden
      viewBox="0 0 24 24"
      className={`shrink-0 ${name === "reading" ? "motion-safe:animate-spin " : ""}${className}`}
    >
      {shapes.map(({ d, ink, width }, i) => {
        const colour = ink && !oneColour ? `var(--icon-${ink})` : "currentColor";
        return width ? (
          <path
            key={i}
            d={d}
            fill="none"
            stroke={colour}
            strokeWidth={width}
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        ) : (
          <path key={i} d={d} fill={colour} fillRule="evenodd" />
        );
      })}
    </svg>
  );
}
