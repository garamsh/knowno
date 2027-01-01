"use client";

import Link from "next/link";
import { useState } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";
import { SettingsGroup, settingsRowClass } from "@/design/settings-list";

import { type Connection, isChatGpt, isClaude, revokeConnection, useConnections } from "./grants";
import { copyText, useSaid } from "./parts";
import { PlusDialog } from "./plus-dialog";
import { words } from "./words";

const day = new Intl.DateTimeFormat("ko-KR", { month: "long", day: "numeric" });
const rowClass = `pressable cursor-pointer ${settingsRowClass}`;

/** A row that chooses an AI: to its page, or where [locked] to the card about 플러스. */
function Pick({ ai, offer }: { ai: "Claude" | "ChatGPT"; offer: (() => void) | null }) {
  const inner = (
    <>
      <span className="flex min-w-0 flex-1 flex-col">
        <span>{ai}</span>
        <span className="text-settings-note break-keep text-muted">
          {ai === "Claude" ? words.pickClaude : words.pickChatGpt}
        </span>
      </span>
      <AppIcon name="chevron-right" className="size-4 text-muted" />
    </>
  );
  return offer ? (
    <button type="button" onClick={offer} className={rowClass}>
      {inner}
    </button>
  ) : (
    <Link href={`/account/connect/${ai.toLowerCase()}`} className={rowClass}>
      {inner}
    </Link>
  );
}

/**
 * AI 연결: the AIs to connect while none is, and after that the connections, each to cut, what to
 * say in one, and the AIs not connected yet. [fresh] is the connection just made, said while it
 * is listed. Where [locked],
 * choosing an AI says it takes 플러스, and what was connected before is still listed and cut.
 */
export function AiConnections({
  locked,
  noteNames,
  fresh,
}: {
  locked: boolean;
  noteNames: string[];
  fresh?: { ai: "Claude" | "ChatGPT"; clientId: string };
}) {
  const { connections, reload } = useConnections();
  const [offering, setOffering] = useState(false);
  const [asked, setAsked] = useState<Connection | null>(null);
  const [cutting, setCutting] = useState(false);
  const [notice, say] = useSaid();

  if (connections === undefined) {
    return (
      <SettingsGroup label={words.connected}>
        <p role="status" className={`${settingsRowClass} text-muted`}>
          <AppIcon name="reading" className="size-6 motion-safe:animate-spin" />
          {words.connected}
        </p>
      </SettingsGroup>
    );
  }
  if (connections === null) {
    return (
      <div role="alert">
        <SettingsGroup label={words.connected}>
          <button type="button" onClick={() => void reload()} className={rowClass}>
            <span className="flex min-w-0 flex-1 flex-col">
              <span className="break-keep">{words.listFailed}</span>
              <span className="text-settings-note text-muted">{words.retry}</span>
            </span>
          </button>
        </SettingsGroup>
      </div>
    );
  }

  const offer = locked
    ? () => {
        setOffering(true);
      }
    : null;
  const unconnected = [
    !connections.some(isClaude) && ("Claude" as const),
    !connections.some(isChatGpt) && ("ChatGPT" as const),
  ].filter((ai) => ai !== false);
  const [first, second = first] = noteNames;
  const sayings =
    first === undefined || second === undefined
      ? [words.sayMake, words.sayPick]
      : [words.sayMake, words.sayAdd(first), words.sayFix(second)];
  const cut = async (one: Connection) => {
    setCutting(true);
    // The list changes only by what the server then answers.
    if (await revokeConnection(one.clientId)) await reload();
    else say(words.cutFailed);
    setCutting(false);
    setAsked(null);
  };
  const [one] = connections;

  return (
    <>
      {fresh && connections.some(({ clientId }) => clientId === fresh.clientId) && (
        <div role="status" className="flex flex-col items-center gap-3 pt-2 pb-1">
          <span className="flex size-14 items-center justify-center rounded-full bg-primary text-on-primary">
            <AppIcon name="check" className="size-7" />
          </span>
          <h2 className="text-whole-front break-keep">{words.linked(fresh.ai)}</h2>
        </div>
      )}
      {one === undefined ? (
        <SettingsGroup label="AI">
          {unconnected.map((ai) => (
            <Pick key={ai} ai={ai} offer={offer} />
          ))}
        </SettingsGroup>
      ) : (
        <>
          <SettingsGroup label={words.connected}>
            {connections.map((each) => (
              <div key={each.clientId} className={`${settingsRowClass} flex-wrap justify-between`}>
                <span className="flex min-w-0 flex-col">
                  <span className="wrap-anywhere">{each.name}</span>
                  <span className="flex items-center gap-1 text-settings-note break-keep text-know">
                    <AppIcon name="check" className="size-4" />
                    {words.connectedOn(day.format(new Date(each.grantedAt)))}
                  </span>
                </span>
                <button
                  type="button"
                  aria-label={words.cutNamed(each.name)}
                  onClick={() => {
                    setAsked(each);
                  }}
                  className={`${buttonClass("destructive", "panel")} -mr-1 px-3`}
                >
                  {words.cut}
                </button>
              </div>
            ))}
          </SettingsGroup>
          {!locked && (
            <SettingsGroup header={words.sayHeader(one.name)}>
              {sayings.map((saying) => (
                <button
                  key={saying}
                  type="button"
                  aria-label={words.copy(saying)}
                  onClick={() => void copyText(saying, words.copied, say)}
                  className={rowClass}
                >
                  <span className="min-w-0 flex-1 break-keep wrap-anywhere">{saying}</span>
                  <AppIcon name="copy" className="size-5 text-muted" />
                </button>
              ))}
            </SettingsGroup>
          )}
          {unconnected.length > 0 && (
            <SettingsGroup header={words.more}>
              {unconnected.map((ai) => (
                <Pick key={ai} ai={ai} offer={offer} />
              ))}
            </SettingsGroup>
          )}
        </>
      )}
      {asked && (
        <Confirm
          title={words.cutTitle(asked.name)}
          consequence={words.cutWhere(asked.name)}
          confirmLabel={words.cutConfirm}
          destructive
          pending={cutting}
          onConfirm={() => void cut(asked)}
          close={() => {
            setAsked(null);
          }}
        />
      )}
      {offering && (
        <PlusDialog
          close={() => {
            setOffering(false);
          }}
        />
      )}
      {notice}
    </>
  );
}
