"use server";

import type { ReactNode } from "react";

import {
  AdminFailureMessage,
  adminTimeZone,
  type FoundUsers,
  NoteList,
  readNotes,
  readTriageQueue,
  readUserPage,
  userListAddress,
  UserTable,
} from "@/features/admin";

import { noteViews } from "./note-views";

/**
 * The users [query] finds, on the page and under the filters [params] name. A server action and
 * not an address, as the search may be an email; `admin_users` refuses a caller who is no admin.
 */
export async function searchUsers(
  query: string,
  params: Record<string, string>,
): Promise<FoundUsers> {
  // Both arguments crossed the network: the address is parsed, and the query goes to the
  // database as a parameter.
  const [{ list, address }, timeZone] = await Promise.all([
    readUserPage(userListAddress(params), query.trim()),
    adminTimeZone(),
  ]);
  if ("failure" in list) {
    return { list: <AdminFailureMessage failure={list.failure} />, total: null };
  }
  return {
    list: <UserTable page={list.data} address={address} timeZone={timeZone} searched />,
    total: list.data.total,
  };
}

/**
 * The notes [query] finds in the view [params] name, by the note's name or its owner's email. A
 * server action for the same reason as [searchUsers]; the read refuses a caller who is no admin.
 */
export async function searchNotes(
  query: string,
  params: Record<string, string>,
): Promise<ReactNode> {
  const view = noteViews.find((known) => known.view === params.view)?.view;
  if (view !== "reported" && view !== "public" && view !== "hidden") return null;
  const [read, verdicts, timeZone] = await Promise.all([
    readNotes(view, query.trim()),
    view === "reported" ? readTriageQueue() : null,
    adminTimeZone(),
  ]);
  if ("failure" in read) return <AdminFailureMessage failure={read.failure} />;
  return (
    <>
      {verdicts !== null && "failure" in verdicts && (
        <AdminFailureMessage failure={verdicts.failure} />
      )}
      <NoteList
        timeZone={timeZone}
        triage={verdicts === null || "failure" in verdicts ? [] : verdicts.data}
        notes={read.data}
        empty="찾는 노트가 없어요. 다른 단어로 검색해 보세요."
      />
    </>
  );
}
