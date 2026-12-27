"use client";

import { type ReactNode, useState } from "react";

import { SearchField } from "@/design/search-field";

import { AdminFailureMessage } from "./admin-failure";
import { useSearched } from "./use-searched";

/**
 * The notes' search over a view's list, run when submitted: [children] as the server drew the
 * whole view until something is searched, then what [search] finds in the view [params] name. The
 * search is held here and sent by a server action, so an email typed reaches neither the address
 * nor the server's request log.
 */
export function NoteSearch({
  params,
  version,
  search,
  children,
}: {
  params: Record<string, string>;
  version: number;
  search: (query: string, params: Record<string, string>) => Promise<ReactNode>;
  children: ReactNode;
}) {
  const [typed, setTyped] = useState("");
  const [searched, setSearched] = useState("");
  const found = useSearched(searched, params, version, search);
  return (
    <>
      {/* The field has no name and the form posts, so a submit before the page is live puts
          nothing in an address either. */}
      <form
        role="search"
        method="post"
        className="w-80 max-w-full"
        onSubmit={(event) => {
          event.preventDefault();
          setSearched(typed.trim());
        }}
      >
        <SearchField
          label="노트 이름이나 만든 사람 이메일로 검색"
          value={typed}
          onChange={(event) => {
            setTyped(event.target.value);
          }}
        />
      </form>
      {found === "failed" ? (
        <AdminFailureMessage failure="unreachable" />
      ) : found === null ? (
        children
      ) : (
        found
      )}
    </>
  );
}
