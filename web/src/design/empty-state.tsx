import Link from "next/link";
import { type MouseEvent, useId } from "react";

import { Mascot } from "./brand";
import { buttonClass } from "./button";

/**
 * A screen's body with nothing to list, as the phone's `SliverEmptyState` draws it (ADR 0348):
 * [title], one sentence of what is missing, [line] under it where one more helps, and the one
 * [action] to take next where
 * there is one, in the middle of what the screen has left.
 *
 * Where the user has made nothing yet, [first], the thinking mascot stands over it and the action
 * is the screen's primary. A search that finds nothing draws no mascot, its action is a secondary
 * button, and its words are a status, said as they change.
 */
export function EmptyState({
  title,
  line,
  action,
  first = false,
}: {
  title: string;
  line?: string;
  action?:
    | { label: string; press: () => void }
    | { label: string; href: string; onClick?: (event: MouseEvent<HTMLAnchorElement>) => void };
  first?: boolean;
}) {
  const id = useId();
  const button = `${buttonClass(first ? "primary" : "secondary")} mt-5.5`;
  return (
    <section
      aria-labelledby={id}
      className="flex flex-1 flex-col items-center justify-center px-1 py-10 text-center"
    >
      {first && <Mascot expression="thinking" className="mb-4.5 size-33" />}
      <div role={first ? undefined : "status"}>
        <h2 id={id} className="text-deck-title break-words break-keep">
          {title}
        </h2>
        {line && <p className="mt-1.5 text-body break-keep text-muted">{line}</p>}
      </div>
      {action &&
        ("href" in action ? (
          <Link href={action.href} onClick={action.onClick} className={button}>
            {action.label}
          </Link>
        ) : (
          <button type="button" onClick={action.press} className={button}>
            {action.label}
          </button>
        ))}
    </section>
  );
}
