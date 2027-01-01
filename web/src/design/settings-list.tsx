import Link from "next/link";
import { type ReactNode, useId } from "react";

import { AppIcon } from "@/design/app-icon";
import type { AppGlyph } from "@/design/icon-drawings";

/** A row of 설정, as the phone's `SettingsRow`: its height, type and focus line. */
export const settingsRowClass =
  "flex min-h-settings-row w-full items-center gap-3 px-4 py-3 text-left text-settings-row first:rounded-t-settings-group last:rounded-b-settings-group focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink";

/** The rows of a group, on the group's colour with hairlines between them. */
export const settingsGroupClass =
  "flex flex-col divide-y divide-hairline rounded-settings-group bg-surface";

/**
 * A group of 설정's rows, as the phone's `SettingsGroup`: a [header] over it that names the region,
 * the rows, [children], and a [note] under it. A group with no header is named [label].
 */
export function SettingsGroup({
  header,
  label,
  note,
  id,
  children,
}: {
  header?: string;
  label?: string;
  note?: ReactNode;
  id?: string;
  children: ReactNode;
}) {
  const ownId = useId();
  const headerId = id ?? ownId;
  return (
    <section
      aria-labelledby={header === undefined ? undefined : headerId}
      aria-label={label}
      className="flex flex-col gap-2"
    >
      {header !== undefined && (
        <h2 id={headerId} className="px-4 text-settings-note text-muted">
          {header}
        </h2>
      )}
      <div className={settingsGroupClass}>{children}</div>
      {note !== undefined && (
        <p className="px-4 text-settings-note break-keep text-muted">{note}</p>
      )}
    </section>
  );
}

/** A row that opens [href]: its [icon], [title], current [value] and a chevron. */
export function SettingsLink({
  href,
  title,
  value,
  icon,
}: {
  href: string;
  title: string;
  value?: string;
  icon?: AppGlyph;
}) {
  return (
    <Link href={href} className={`pressable ${settingsRowClass}`}>
      {icon && <AppIcon name={icon} className="size-6" />}
      <span className="min-w-0 flex-1 break-keep">{title}</span>
      {value !== undefined && <span className="text-muted">{value}</span>}
      <AppIcon name="chevron-right" className="size-4 text-muted" />
    </Link>
  );
}

/** A row that only says [title] and its [value], which drops under it where the two do not fit. */
export function SettingsValue({ title, value }: { title: string; value: string }) {
  return (
    <p className={`${settingsRowClass} flex-wrap justify-between gap-y-0`}>
      <span className="break-keep">{title}</span>
      <span className="min-w-0 break-all text-muted">{value}</span>
    </p>
  );
}

/** A page 설정 opens: a bar with the way [back] and the [title] in its middle, then the groups. */
export function SettingsPage({
  title,
  back = "/account",
  children,
}: {
  title: string;
  back?: string;
  children: ReactNode;
}) {
  return (
    <div data-settings className="mx-auto flex w-full max-w-list flex-1 flex-col gap-5">
      <header data-slot="header" className="flex items-center gap-2">
        <Link
          href={back}
          aria-label="뒤로"
          className="pressable -ml-3 flex size-tap-target shrink-0 items-center justify-center rounded-button focus-visible:outline-2 focus-visible:outline-ink"
        >
          <AppIcon name="back" className="size-6" />
        </Link>
        <h1 className="min-w-0 flex-1 text-center text-settings-bar">{title}</h1>
        <span aria-hidden className="-mr-3 size-tap-target shrink-0" />
      </header>
      {children}
    </div>
  );
}
