import { ChevronLeft, ChevronRight } from "lucide-react";
import Link from "next/link";
import type { ReactNode } from "react";

/**
 * Where a column holds its header and its cells from 1024 px (`design/frames.md` §Table): a chip
 * column centred, a number at the end in tabular figures; text, the default, at the start.
 */
export type Align = "center" | "end";

const aligned: Record<Align, string> = {
  center: "lg:text-center",
  end: "tabular-nums lg:text-right",
};

/**
 * A table of the admin area, as `design/frames.md` §Table lays one out: from 1024 px one surface on
 * its edge, its header row in the `section` type, its rows split by hairlines; below it the header
 * row goes and each row is a card of its own, its cells wrapping, each naming what it holds through
 * [CellLabel].
 */
export function AdminTable({
  label,
  head,
  children,
}: {
  label: string;
  /** Each column's heading, aligned as its cells are. */
  head: readonly { label: string; align?: Align; width?: string }[];
  children: ReactNode;
}) {
  return (
    <div className="lg:overflow-x-auto lg:rounded-lg lg:border lg:border-hairline lg:bg-surface">
      <table aria-label={label} className="w-full border-collapse text-body max-lg:block">
        {head.some((column) => column.width !== undefined) && (
          <colgroup className="max-lg:hidden">
            {head.map((column) => (
              <col key={column.label} style={{ width: column.width }} />
            ))}
          </colgroup>
        )}
        <thead className="max-lg:hidden">
          <tr className="border-b border-hairline">
            {head.map((column) => (
              <th
                key={column.label}
                scope="col"
                className={`h-9 px-3.5 text-left text-caption font-medium whitespace-nowrap text-muted ${
                  column.align === undefined ? "" : aligned[column.align]
                }`}
              >
                {column.label}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="max-lg:flex max-lg:flex-col max-lg:gap-row-gap max-lg:pb-2 lg:divide-y lg:divide-hairline">
          {children}
        </tbody>
      </table>
    </div>
  );
}

/**
 * A row of an [AdminTable], a card of its own below 1024 px; [current] marks the one a side panel
 * shows on the ground, and [linked] lets a link in it stretch over the whole row.
 */
export function rowClass({
  current = false,
  linked = false,
}: { current?: boolean; linked?: boolean } = {}): string {
  return `max-lg:flex max-lg:flex-wrap max-lg:items-center max-lg:gap-x-3 max-lg:gap-y-1 max-lg:rounded-row max-lg:border max-lg:border-hairline max-lg:bg-surface max-lg:px-4 max-lg:py-3 ${
    linked ? "relative pressable" : ""
  } ${current ? "lg:bg-accent/12" : ""}`;
}

/** A cell of an [AdminTable], aligned as its column's heading; a [lead] one alone on its line below 1024 px. */
export function cellClass({ align, lead = false }: { align?: Align; lead?: boolean } = {}): string {
  return `lg:h-10 lg:px-3.5 lg:py-1 align-middle max-lg:empty:hidden ${
    align === undefined ? "" : aligned[align]
  } ${lead ? "max-lg:min-w-0 max-lg:basis-full" : "max-lg:text-caption max-lg:text-ink-2"}`;
}

/** What a cell holds, said before its value below 1024 px, where the header row is not shown. */
export function CellLabel({ children }: { children: string }) {
  return <span className="lg:hidden">{children} </span>;
}

/** The pages to offer around [current] of [count]: the first, the last, and the two beside it. */
export function pagesAround(current: number, count: number): (number | "gap")[] {
  const shown = [...new Set([1, current - 1, current, current + 1, count])]
    .filter((page) => page >= 1 && page <= count)
    .sort((a, b) => a - b);
  const pages: (number | "gap")[] = [];
  for (const page of shown) {
    const last = pages.at(-1);
    // A gap that would hide one page shows that page instead.
    if (typeof last === "number" && page - last === 2) pages.push(last + 1);
    else if (typeof last === "number" && page - last > 2) pages.push("gap");
    pages.push(page);
  }
  return pages;
}

/**
 * The pager under a table: which rows of how many it shows, as "1–20 / 1,284", and at its end the
 * page before, the page of how many, which opens any of them, and the page after, each a link
 * [href] makes.
 */
export function Pager({
  label,
  page,
  size,
  total,
  href,
}: {
  label: string;
  /** The page shown, from 1. */
  page: number;
  size: number;
  total: number;
  href: (page: number) => string;
}) {
  const count = Math.max(1, Math.ceil(total / size));
  const first = total === 0 ? 0 : (page - 1) * size + 1;
  const last = Math.min(page * size, total);
  const step =
    "flex size-8.5 items-center justify-center rounded-md border border-outline bg-surface";
  const around = pagesAround(page, count).filter((shown) => shown !== "gap");
  return (
    <nav aria-label={label} className="flex flex-wrap items-center gap-2 text-ink-2">
      <p>
        {first.toLocaleString("ko-KR")}–{last.toLocaleString("ko-KR")} /{" "}
        {total.toLocaleString("ko-KR")}
      </p>
      <ul className="ml-auto flex items-center gap-2">
        <li>
          {page > 1 ? (
            <Link href={href(page - 1)} aria-label="이전 페이지" className={step}>
              <ChevronLeft aria-hidden className="size-4" />
            </Link>
          ) : (
            <span aria-hidden className={`${step} opacity-50`}>
              <ChevronLeft className="size-4" />
            </span>
          )}
        </li>
        <li>
          {/* Keyed, so the list of pages is shut again on the page it opened. */}
          <PageJump
            key={page}
            page={page}
            count={count}
            pages={around.map((shown) => ({ page: shown, href: href(shown) }))}
          />
        </li>
        <li>
          {page < count ? (
            <Link href={href(page + 1)} aria-label="다음 페이지" className={step}>
              <ChevronRight aria-hidden className="size-4" />
            </Link>
          ) : (
            <span aria-hidden className={`${step} opacity-50`}>
              <ChevronRight className="size-4" />
            </span>
          )}
        </li>
      </ul>
    </nav>
  );
}

/**
 * "1 / 72", opening the pages near the one shown and the first and last, the pages a pager's own
 * numbers offered.
 */
function PageJump({
  page,
  count,
  pages,
}: {
  page: number;
  count: number;
  pages: readonly { page: number; href: string }[];
}) {
  return (
    <details className="relative">
      <summary className="flex h-8.5 cursor-pointer list-none items-center rounded-md px-1">
        {page.toLocaleString("ko-KR")} / {count.toLocaleString("ko-KR")}
      </summary>
      <ul className="absolute right-0 bottom-full z-10 mb-1 flex flex-col rounded-md border border-outline bg-surface py-1">
        {pages.map((shown) => (
          <li key={shown.page}>
            <Link
              href={shown.href}
              aria-current={shown.page === page ? "page" : undefined}
              aria-label={`${String(shown.page)}페이지`}
              className={`flex min-h-8.5 items-center justify-end px-4 ${shown.page === page ? "bg-accent/12 text-ink" : ""}`}
            >
              {shown.page.toLocaleString("ko-KR")}
            </Link>
          </li>
        ))}
      </ul>
    </details>
  );
}
