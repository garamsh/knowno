import type { ReactNode } from "react";

/**
 * A card's front and its answer side by side, a line between them, both centred in their height,
 * as the phone's `SideBySide`: in a `@container` too narrow for both, the answer under the front.
 * [line] colours the line.
 */
export function SideBySide({
  front,
  back,
  line = "border-line",
  className = "",
}: {
  front: ReactNode;
  back: ReactNode;
  line?: string;
  className?: string;
}) {
  return (
    <span
      className={`block w-full @min-[15rem]:grid @min-[15rem]:grid-cols-[42%_1fr] ${className}`}
    >
      <span className="block min-w-0 text-body-strong @min-[15rem]:self-center @min-[15rem]:pr-2">
        {front}
      </span>
      <span
        className={`mt-2 block min-w-0 border-t pt-2 text-body @min-[15rem]:mt-0 @min-[15rem]:flex @min-[15rem]:items-center @min-[15rem]:border-t-0 @min-[15rem]:border-l @min-[15rem]:pt-0 @min-[15rem]:pl-4 ${line}`}
      >
        <span className="block min-w-0">{back}</span>
      </span>
    </span>
  );
}
