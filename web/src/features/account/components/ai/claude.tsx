"use client";

import Link from "next/link";
import { useState } from "react";

import { buttonClass } from "@/design/button";

import { useChecking } from "./checking";
import {
  actClass,
  Address,
  copyText,
  Marked,
  NotYet,
  Step,
  type StepState,
  useSaid,
} from "./parts";
import { AddressPicture, MenuPicture, PastePicture, SignInPicture } from "./pictures";
import { CLAUDE_CONNECT_URL, CLAUDE_CONNECTORS_URL, MCP_SERVER_URL, words } from "./words";

const card = "flex flex-col gap-4 rounded-settings-group bg-surface px-4 py-5";
const Say = ({ children }: { children: string }) => (
  <p className="text-body break-keep">
    <Marked words={children} />
  </p>
);
const away = { target: "_blank", rel: "noopener noreferrer" } as const;

/** Connecting Claude by its filled-in window: what is pressed there, and the one link to it. */
export function ClaudeConnect() {
  const [notice, say] = useSaid();
  const { opened, missed, open, check } = useChecking("Claude", say);
  return (
    <>
      <section className={card}>
        <h2 className="text-settings-row font-semibold break-keep">{words.claudeWindow}</h2>
        <ol className="flex flex-col">
          <Step number={1} state="listed">
            <Say>{words.checkAddress}</Say>
            <AddressPicture />
            <p className="text-settings-note break-keep text-muted">{words.filledNote}</p>
          </Step>
          <Step number={2} state="listed">
            <Say>{words.confirmAdd}</Say>
          </Step>
          <Step number={3} state="listed">
            <Say>{words.signIn}</Say>
            <SignInPicture />
          </Step>
          <Step number={4} state="listed" last>
            <Say>{words.onceMore}</Say>
          </Step>
        </ol>
        {missed && <NotYet more={words.alreadyAdded} />}
        {opened ? (
          <>
            <button type="button" onClick={check} className={actClass}>
              {words.check}
            </button>
            <a
              href={CLAUDE_CONNECT_URL}
              {...away}
              onClick={open}
              className={`${buttonClass("accentText", "panel")} w-full`}
            >
              {words.reopenClaude}
            </a>
          </>
        ) : (
          <a href={CLAUDE_CONNECT_URL} {...away} onClick={open} className={actClass}>
            {words.connectClaude}
          </a>
        )}
      </section>
      <Link
        href="/account/connect/claude/manual"
        className="pressable flex min-h-tap-target items-center self-center px-3 text-center text-settings-note break-keep text-muted underline underline-offset-4"
      >
        {words.byHandLink}
      </Link>
      {notice}
    </>
  );
}

/** Adding the server by hand, a step open at a time. */
export function ClaudeByHand() {
  const [notice, say] = useSaid();
  const { missed, open, check } = useChecking("Claude", say);
  const [now, setNow] = useState(1);
  const state = (step: number): StepState =>
    step < now ? "done" : step === now ? "open" : "ahead";
  const back = (step: number) =>
    step < now
      ? () => {
          setNow(step);
        }
      : undefined;
  return (
    <>
      <ol className="flex flex-col rounded-settings-group bg-surface px-4 py-5">
        <Step number={1} state={state(1)} title={words.copyStep} back={back(1)}>
          <Address shown={MCP_SERVER_URL.slice("https://".length)} />
          <button
            type="button"
            onClick={() =>
              void copyText(MCP_SERVER_URL, words.addressCopied, say).then((done) => {
                if (done) setNow(2);
              })
            }
            className={`${actClass} mt-2`}
          >
            {words.copyAddress}
          </button>
        </Step>
        <Step number={2} state={state(2)} title={words.addStep("Claude")} back={back(2)}>
          <div>
            <Say>{words.menuPick}</Say>
            <MenuPicture add="추가" other="플러그인 업로드" pick="커스텀 커넥터 추가" />
          </div>
          <div className="mt-2">
            <Say>{words.paste}</Say>
            <PastePicture />
            <p className="mt-2 text-settings-note break-keep text-muted">{words.warningNote}</p>
          </div>
          <div className="mt-2">
            <Say>{words.confirmAdd}</Say>
          </div>
          <a
            href={CLAUDE_CONNECTORS_URL}
            {...away}
            onClick={() => {
              open();
              setNow(3);
            }}
            className={`${actClass} mt-2`}
          >
            {words.openAi("Claude")}
          </a>
          <p className="text-center text-settings-note break-keep text-muted lg:hidden">
            {words.ifMissing}
          </p>
        </Step>
        <Step number={3} state={state(3)} title={words.loginStep} last>
          <div>
            <Say>{words.loginClaude}</Say>
            <SignInPicture />
          </div>
          <Say>{words.onceMore}</Say>
          {missed && <NotYet more={words.alreadyAdded} />}
          <button type="button" onClick={check} className={`${actClass} mt-2`}>
            {words.check}
          </button>
        </Step>
      </ol>
      {notice}
    </>
  );
}
