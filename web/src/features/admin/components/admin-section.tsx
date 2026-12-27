import { Fragment, type ReactNode } from "react";

import { buttonClass } from "@/design/button";

/** One group of rows: a bordered surface, split by hairlines. */
export const group =
  "flex flex-col divide-y divide-hairline overflow-hidden rounded-group bg-surface";

/** A row inside a [group]. */
export const row = "flex flex-col gap-1 px-4 py-2.5";

/** A row inside a [group] that opens a page: the whole row is the link, pressed as one. */
export const linkRow =
  "pressable flex min-h-10 items-center justify-between gap-3 px-4 py-2 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink";

/** A line of a form inside a [group]: its label at the start, its field at the end. */
export const formLine = "flex min-h-11 items-center justify-between gap-3 px-4";

/** A field on a [formLine]: a [field] a control high, its value at the end. */
export const formInput = "h-8.5 min-w-0 px-2 text-right";

/**
 * The admin area's buttons by role, each the one button (`@/design/button`) at the start of its
 * column: the screen's one primary, a secondary on the surface, a destructive one as red text, and
 * the red fill only as the last step of an action that cannot be undone (`design/principles.md`
 * §One primary action per screen).
 */
export const button = {
  primary: `${buttonClass("primary", "header")} self-start`,
  secondary: `${buttonClass("secondary", "header")} self-start`,
  destructive: `${buttonClass("destructive", "header")} self-start`,
  destructiveFinal: `${buttonClass("destructiveFinal", "header")} self-start`,
  /** An action in a row or a card. */
  row: `${buttonClass("secondary", "header")} w-fit self-start`,
  /** A destructive action in a row or a menu: red text. */
  rowDestructive: `${buttonClass("destructive", "header")} w-fit self-start`,
} as const;

/** A field inside a group: no border until it is focused, then a 1.5 px ink outline. */
export const field =
  "min-w-0 rounded-field bg-transparent text-body text-ink placeholder:text-muted focus:outline-[1.5px] focus:outline-ink";

/** A filter over a list, a native select in an outline a control high. */
export const filter =
  "h-8.5 min-w-0 rounded-field border border-outline bg-surface px-2.75 text-body text-ink focus-visible:outline-2 focus-visible:-outline-offset-1 focus-visible:outline-ink";

/** A field's name over its control. */
export const stacked = "flex flex-col gap-1.5 text-caption text-muted";

/** A control as wide as its form: a text field or a select in an outline. */
export const control =
  "h-8.5 w-full min-w-0 rounded-field border border-outline bg-surface px-2.75 text-body text-ink focus-visible:outline-2 focus-visible:-outline-offset-1 focus-visible:outline-ink";

/** A fact: its term, its value, and a [detail] on a smaller muted line under the value. */
export type Fact = readonly [term: string, value: string, detail?: string];

/**
 * A set of facts, each a term in `ink-2` and its value in `ink`, one weight for each, on one row of
 * a [group]; a value's parts between " · " are each kept whole, so a model's id or a date wraps as
 * one. [children], rows that act on the facts, end the group.
 */
export function Facts({ facts, children }: { facts: readonly Fact[]; children?: ReactNode }) {
  return (
    <div className={group}>
      <dl className="flex flex-col divide-y divide-hairline">
        {facts.map(([term, value, detail]) => (
          <div key={term} className="flex items-baseline justify-between gap-3 px-4 py-2.5">
            <dt className="shrink-0 text-body text-ink-2">{term}</dt>
            <dd className="flex min-w-0 flex-col items-end text-right text-body text-ink tabular-nums">
              <span>
                <Parts text={value} />
              </span>
              {detail !== undefined && (
                <span className={`${whole} text-caption text-muted`}>{detail}</span>
              )}
            </dd>
          </div>
        ))}
      </dl>
      {children}
    </div>
  );
}

/** A row ending a [group] that opens a sheet: its label in `ink` and a chevron, pressed as one. */
export const actionRow = `${linkRow} w-full text-left text-body text-ink`;

/**
 * A part of a line kept whole, as a word is: it moves to the next line rather than break at a
 * hyphen or a slash, and breaks inside only where it is longer than a whole line
 * (`design/principles.md` §Nothing clipped).
 */
const whole = "inline-block max-w-full break-words";

/** [text]'s parts between " · ", each kept whole, so a model's id or a date wraps as one. */
export function Parts({ text }: { text: string }) {
  return text.split(" · ").map((part, index) => (
    <Fragment key={index}>
      {index > 0 && " · "}
      <span className={whole}>{part}</span>
    </Fragment>
  ));
}

/**
 * An email that may break before its `@`, where `break-words` would otherwise break it at any
 * letter. Its text stays one run, so a screen reader and an accessible name read it whole.
 */
export function Email({ email }: { email: string }) {
  const at = email.lastIndexOf("@");
  if (at <= 0) return email;
  return (
    <>
      {email.slice(0, at)}
      <wbr />
      {email.slice(at)}
    </>
  );
}

/** What a list shows with nothing in it: what is true, then what to do. */
export function Empty({ children }: { children: string }) {
  return <p className="px-1 text-body text-ink-2">{children}</p>;
}
