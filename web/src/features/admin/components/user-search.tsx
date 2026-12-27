"use client";

import { type ReactNode, useState } from "react";

import { type UserListAddress, usersHref } from "../user-list";
import { AdminFailureMessage } from "./admin-failure";
import { PageBody, PageHeader } from "./admin-ui";
import { useSearched } from "./use-searched";
import { UserFilters } from "./user-filters";

/** A page of the users a search found: the list drawn, and how many it found where it could. */
export type FoundUsers = { list: ReactNode; total: number | null };

/** "N명", or nothing where the count could not be read. */
const count = (total: number | null) =>
  total === null ? undefined : `${total.toLocaleString("ko-KR")}명`;

/**
 * 사용자 under its search (ADR 0181): the header with the count, the search and filters, and the
 * list, [children] as the server drew it for [address] until something is searched, then what
 * [search] finds; [panel] stands beside them. The search is held here and sent by a server action,
 * so an email typed reaches neither the address nor the server's request log.
 */
export function UserSearch({
  address,
  total,
  version,
  search,
  notice,
  panel,
  children,
}: {
  address: UserListAddress;
  total: number | null;
  version: number;
  search: (query: string, params: Record<string, string>) => Promise<FoundUsers>;
  notice: ReactNode;
  panel: ReactNode;
  children: ReactNode;
}) {
  const [searched, setSearched] = useState("");
  const params = Object.fromEntries(new URL(usersHref(address), "http://admin").searchParams);
  const found = useSearched(searched, params, version, search);
  return (
    <div className="flex min-w-0 flex-1 flex-col">
      <PageHeader
        title="사용자"
        note={count(found === null || found === "failed" ? total : found.total)}
      />
      <div className="flex min-w-0 flex-1 items-stretch">
        <div className="flex min-w-0 flex-1 flex-col">
          <PageBody list>
            <UserFilters address={address} searched={searched} onSearch={setSearched} />
            {notice}
            {found === "failed" ? (
              <AdminFailureMessage failure="unreachable" />
            ) : found === null ? (
              children
            ) : (
              found.list
            )}
          </PageBody>
        </div>
        {panel}
      </div>
    </div>
  );
}
