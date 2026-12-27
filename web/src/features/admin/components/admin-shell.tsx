"use client";

import {
  Camera,
  CreditCard,
  ExternalLink,
  FileText,
  Flag,
  History,
  Key,
  LayoutDashboard,
  LogOut,
  MessageSquare,
  Shield,
  Users,
  X,
} from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Fragment, type ReactNode, startTransition, useActionState, useId, useState } from "react";

import { signOut, type SignOutState } from "@/features/account/actions";
import { buttonClass } from "@/design/button";
import { useModalDialog } from "@/design/sheet";
import { leaveThen } from "@/design/use-back-entry";

import { opensElsewhere } from "../opens-elsewhere";
import { AdminBrand } from "./admin-brand";

const under = (href: string) => (path: string) => path === href || path.startsWith(`${href}/`);

/**
 * The admin area's sections on the admin host, one per job, in the menu's groups (ADR 0281), each
 * with the paths it is current on.
 */
const groups = [
  {
    label: null,
    sections: [
      { href: "/", label: "개요", icon: LayoutDashboard, current: (path: string) => path === "/" },
    ],
  },
  {
    label: "운영",
    sections: [
      { href: "/users", label: "사용자", icon: Users, current: under("/users") },
      { href: "/reports", label: "신고", icon: Flag, current: under("/reports") },
      { href: "/decks", label: "공개 노트", icon: FileText, current: under("/decks") },
    ],
  },
  {
    label: "AI",
    sections: [
      { href: "/ai", label: "사진 읽기", icon: Camera, current: under("/ai") },
      { href: "/assistant", label: "말랑이", icon: MessageSquare, current: under("/assistant") },
    ],
  },
  {
    label: "설정",
    sections: [
      { href: "/plans", label: "요금제", icon: CreditCard, current: under("/plans") },
      { href: "/keys", label: "키와 비밀값", icon: Key, current: under("/keys") },
      { href: "/admins", label: "관리자", icon: Shield, current: under("/admins") },
      { href: "/log", label: "작업 기록", icon: History, current: under("/log") },
    ],
  },
] as const;

/** What the shell shows besides the page: the open reports' count, the account and the service. */
type Account = {
  /** The open reports' count, or null while it could not be read, which 개요 then says. */
  openReports: number | null;
  /** The signed-in admin's email. */
  email: string;
  /** The service's address, which "서비스 열기" opens, or null where the request did not name it. */
  serviceUrl: string | null;
};

/**
 * 로그아웃, held by the shell so it outlives the full-screen menu that may start it: its state,
 * its dispatch and whether it runs.
 */
type SignOut = {
  state: SignOutState;
  action: () => void;
  pending: boolean;
};

/**
 * Where a link of the full-screen menu goes: the menu's history entry is dropped first, then the
 * menu closes and the page opens, as the phone pops a route before it pushes the next.
 */
type Leave = (then: () => void) => void;

const focus = "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink";

/**
 * The admin host's shell (ADR 0178), with none of the service's menus: from 1024 px a side menu
 * beside the page, pinned as it scrolls, holding the brand, the sections and at its
 * foot the account, "서비스 열기" and 로그아웃; below 1024 px a bar over the page holding the
 * brand and "메뉴", which opens the same menu as a full screen. The skip link leads past them to
 * the page, whose Korean breaks only between words.
 */
export function AdminShell({ children, ...account }: Account & { children: ReactNode }) {
  const path = usePathname();
  const [menuOpen, setMenuOpen] = useState(false);
  const [state, action, pending] = useActionState(signOut, { error: null });
  const signingOut: SignOut = { state, action, pending };
  return (
    <div className="flex min-h-dvh">
      <a
        href="#main"
        className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-20 focus:rounded-button focus:bg-surface focus:px-4 focus:py-3 focus:text-label focus:text-ink focus:outline-2 focus:outline-ink"
      >
        본문으로 건너뛰기
      </a>
      <div className="hidden w-58 shrink-0 border-r border-hairline bg-side lg:block">
        <div className="sticky top-0 flex h-dvh flex-col overflow-y-auto px-2.5 py-3.5">
          <Brand />
          <nav aria-label="관리 메뉴">
            <Sections path={path} openReports={account.openReports} />
          </nav>
          <Foot {...account} signOut={signingOut} />
        </div>
      </div>
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="flex items-center justify-between gap-3 border-b border-hairline bg-side px-4 py-2 lg:hidden">
          <Brand />
          <button
            type="button"
            aria-haspopup="dialog"
            onClick={() => {
              setMenuOpen(true);
            }}
            className={buttonClass("secondary", "header")}
          >
            메뉴
          </button>
        </header>
        <main
          id="main"
          tabIndex={-1}
          className="flex w-full flex-1 flex-col pb-12 break-keep focus:outline-none"
        >
          {children}
        </main>
      </div>
      {menuOpen && (
        <MenuScreen
          path={path}
          {...account}
          signOut={signingOut}
          close={() => {
            setMenuOpen(false);
          }}
        />
      )}
    </div>
  );
}

/** The menu below 1024 px, the whole screen, named 관리 메뉴, closed by "닫기", Escape or the back. */
function MenuScreen({
  path,
  close,
  signOut: signingOut,
  ...account
}: Account & { path: string; close: () => void; signOut: SignOut }) {
  const dialog = useModalDialog(close);
  const heading = useId();
  const router = useRouter();
  const leave: Leave = (then) => {
    leaveThen(() => {
      close();
      then();
    });
  };
  return (
    <dialog
      {...dialog}
      aria-labelledby={heading}
      className="fixed inset-0 m-0 h-dvh max-h-none w-full max-w-none overflow-y-auto bg-side p-0 break-keep text-ink lg:hidden"
    >
      <div className="flex min-h-full flex-col px-4 pt-2 pb-7">
        <header className="flex items-center justify-between gap-3">
          <h2 id={heading} className="text-title">
            관리 메뉴
          </h2>
          <button
            type="button"
            aria-label="닫기"
            onClick={close}
            className={`pressable flex size-tap-target shrink-0 items-center justify-center rounded-button ${focus}`}
          >
            <X aria-hidden className="size-5" />
          </button>
        </header>
        <nav aria-label="관리 메뉴">
          <Sections
            path={path}
            openReports={account.openReports}
            onNavigate={(href) => {
              leave(() => {
                router.push(href);
              });
            }}
          />
        </nav>
        <Foot {...account} signOut={signingOut} leave={leave} />
      </div>
    </dialog>
  );
}

/** The mark and 알아몰라 beside "관리자", opening 개요. */
function Brand() {
  return (
    <Link
      href="/"
      aria-label="알아몰라 관리자, 개요"
      className={`flex h-9 items-center self-start rounded-md px-2 ${focus}`}
    >
      <AdminBrand />
    </Link>
  );
}

/**
 * The sections under their groups' names, the current one on the accent's tint, 신고 carrying the
 * open reports' count; [onNavigate] takes a link's press where the menu must close first.
 */
function Sections({
  path,
  openReports,
  onNavigate,
}: {
  path: string;
  openReports: number | null;
  onNavigate?: (href: string) => void;
}) {
  return groups.map((group) => (
    <Fragment key={group.label ?? ""}>
      {group.label === null ? (
        <div aria-hidden className="h-3.5" />
      ) : (
        <p aria-hidden className="mt-5 mb-1 px-2.5 text-micro leading-5 text-muted">
          {group.label}
        </p>
      )}
      <ul aria-label={group.label ?? undefined} className="flex flex-col">
        {group.sections.map(({ href, label, icon: Icon, current }) => {
          const selected = current(path);
          return (
            <li key={href}>
              <Link
                href={href}
                onClick={
                  onNavigate &&
                  ((event) => {
                    if (opensElsewhere(event)) return;
                    event.preventDefault();
                    onNavigate(href);
                  })
                }
                aria-current={selected ? "page" : undefined}
                className={`flex h-8.5 items-center gap-2.5 rounded-md px-2.5 font-medium ${focus} ${
                  selected ? "bg-accent/12 text-ink" : "text-ink-2"
                }`}
              >
                <Icon
                  aria-hidden
                  className={`size-4 ${selected ? "text-accent" : ""}`}
                  strokeWidth={1.7}
                />
                {label}
                {href === "/reports" && openReports !== null && openReports > 0 && (
                  <span className="ml-auto rounded-sm bg-bad/10 px-1.5 text-micro font-semibold text-bad">
                    <span className="sr-only">, 새 신고 </span>
                    {openReports}
                    <span className="sr-only">건</span>
                  </span>
                )}
              </Link>
            </li>
          );
        })}
      </ul>
    </Fragment>
  ));
}

/**
 * The menu's foot, one line: the account's email, then icons for "서비스 열기" in a new tab and
 * for 로그아웃, which ends this host's session alone and opens its sign-in; [leave] closes the
 * full-screen menu first.
 */
function Foot({
  email,
  serviceUrl,
  signOut: { state, action, pending },
  leave,
}: Account & { signOut: SignOut; leave?: Leave }) {
  return (
    <div className="mt-auto border-t border-hairline pt-3">
      <div className="flex h-5 items-center">
        <p title={email} className="min-w-0 flex-1 truncate px-2 text-caption text-muted">
          {email}
        </p>
        {serviceUrl !== null && (
          <a
            href={serviceUrl}
            target="_blank"
            rel="noopener"
            title="서비스 열기"
            aria-label="서비스 열기, 새 탭"
            className={footIcon}
          >
            <ExternalLink aria-hidden className="size-4" strokeWidth={1.7} />
          </a>
        )}
        <form
          action={action}
          onSubmit={(event) => {
            if (!leave) return;
            event.preventDefault();
            leave(() => {
              startTransition(action);
            });
          }}
        >
          <button
            type="submit"
            disabled={pending}
            aria-busy={pending}
            title="로그아웃"
            aria-label="로그아웃"
            className={footIcon}
          >
            <LogOut aria-hidden className="size-4" strokeWidth={1.7} />
          </button>
        </form>
      </div>
      {state.error && (
        <p role="alert" className="px-1 text-caption text-dont-know-text">
          {state.error}
        </p>
      )}
    </div>
  );
}

const footIcon = `pressable flex size-tap-target shrink-0 items-center justify-center rounded-button text-muted ${focus}`;
