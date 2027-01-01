/**
 * Small drawings of the places of Claude's and ChatGPT's screens that are pressed, each with what
 * to press ringed. The words over them say it, so they are hidden from screen readers.
 */
import type { ReactNode } from "react";

import { AppIcon } from "@/design/app-icon";

import { CONNECTOR_NAME, MCP_SERVER_URL } from "./words";

const shown = MCP_SERVER_URL.slice("https://".length);
const [host = ""] = shown.split("/");

function Picture({ children }: { children: ReactNode }) {
  return (
    <div
      aria-hidden
      className="mt-2 flex flex-col gap-2.5 rounded-settings-group bg-ground p-2.5 text-settings-note select-none"
    >
      {children}
    </div>
  );
}

const ring = "ring-2 ring-primary ring-offset-2 ring-offset-ground";

const Press = ({ children }: { children: ReactNode }) => (
  <span className={`self-end rounded-field bg-ink px-3 py-1.5 font-medium text-surface ${ring}`}>
    {children}
  </span>
);

const Field = ({ label, children }: { label: string; children: ReactNode }) => (
  <span className="flex flex-col gap-1">
    <span className="text-muted">{label}</span>
    <span className="truncate rounded-field border border-hairline bg-surface px-2.5 py-1.5">
      {children}
    </span>
  </span>
);

export const AddressPicture = () => (
  <Picture>
    <Field label="서버 URL">
      <b className="font-semibold">{host}</b>
      <span className="text-muted">{shown.slice(host.length)}</span>
    </Field>
    <Press>계속</Press>
  </Picture>
);

export const SignInPicture = () => (
  <Picture>
    <span className="flex flex-wrap items-center justify-between gap-2 rounded-field bg-surface px-3 py-2.5">
      <span className="flex flex-col">
        <span className="font-medium">{CONNECTOR_NAME}</span>
        <span className="text-muted">연결되지 않음</span>
      </span>
      <Press>연결</Press>
    </span>
  </Picture>
);

export const MenuPicture = ({
  add,
  other,
  pick,
}: {
  add: string;
  other?: string;
  pick: string;
}) => (
  <Picture>
    <Press>{add}</Press>
    <span className="flex flex-col gap-0.5 self-end rounded-settings-group bg-surface p-1.5">
      {other !== undefined && <span className="px-2.5 py-1 text-muted">{other}</span>}
      <span className="rounded-field px-2.5 py-1 font-medium ring-2 ring-primary">{pick}</span>
    </span>
  </Picture>
);

/** Claude's window opened by hand: the address, the yellow notice and 계속. */
export const PastePicture = () => (
  <Picture>
    <Field label="서버 URL">{shown}</Field>
    <span className="h-6 rounded-field bg-tint-amber" />
    <Press>계속</Press>
  </Picture>
);

export const ChatGptFieldsPicture = () => (
  <Picture>
    <Field label="Name">{CONNECTOR_NAME}</Field>
    <Field label="Server URL">{shown}</Field>
  </Picture>
);

export const ChatGptCreatePicture = () => (
  <Picture>
    <span className="flex items-center gap-2">
      <span className="flex size-5 shrink-0 items-center justify-center rounded-field bg-ink text-surface">
        <AppIcon name="check" className="size-3" />
      </span>
      I understand and want to continue
    </span>
    <Press>Create as a plugin</Press>
  </Picture>
);

export const ContinuePicture = () => (
  <Picture>
    <Press>Continue to {CONNECTOR_NAME}</Press>
  </Picture>
);
