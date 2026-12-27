import Link from "next/link";
import type { ReactNode } from "react";

import { CloseOnEscape } from "./close-on-escape";

/**
 * A page's right column about what is chosen in it, named [label] and closed by [close]: from
 * 1536 px a column beside the page under its heading bar, below it a layer over the page from the right, above a scrim
 * that closes it, as the Escape key does.
 */
export function SidePanel({
  label,
  close,
  children,
}: {
  label: string;
  close: string;
  children: ReactNode;
}) {
  return (
    <>
      <Link
        href={close}
        aria-hidden
        tabIndex={-1}
        data-scrim
        className="fixed inset-0 z-20 bg-scrim 2xl:hidden"
      />
      <aside
        aria-label={label}
        tabIndex={-1}
        data-over-page
        className="fixed inset-y-0 right-0 z-30 flex w-115 max-w-full flex-col overflow-y-auto border-l border-hairline bg-side focus:outline-none 2xl:sticky 2xl:top-0 2xl:z-auto 2xl:h-[calc(100dvh-3.5rem)] 2xl:shrink-0"
      >
        <CloseOnEscape href={close} />
        {children}
      </aside>
    </>
  );
}

/**
 * A column beside a page's tables that, once [chosen] by the address, lies over the page from the
 * right below 1536 px, as a [SidePanel] does, [close] leaving it; unchosen it stays where it is.
 */
export function ChosenColumn({
  label,
  chosen,
  close,
  children,
}: {
  label: string;
  chosen: boolean;
  close: string;
  children: ReactNode;
}) {
  return (
    <>
      {chosen && (
        <Link
          href={close}
          aria-hidden
          tabIndex={-1}
          data-scrim
          className="fixed inset-0 z-20 bg-scrim 2xl:hidden"
        />
      )}
      <aside
        aria-label={label}
        tabIndex={-1}
        data-over-page={chosen ? true : undefined}
        className={`flex min-w-0 flex-col gap-4.5 focus:outline-none ${
          chosen
            ? "max-2xl:fixed max-2xl:inset-y-0 max-2xl:right-0 max-2xl:z-30 max-2xl:w-115 max-2xl:max-w-full max-2xl:overflow-y-auto max-2xl:border-l max-2xl:border-hairline max-2xl:bg-side max-2xl:p-4"
            : ""
        }`}
      >
        {chosen && <CloseOnEscape href={close} />}
        {children}
      </aside>
    </>
  );
}
