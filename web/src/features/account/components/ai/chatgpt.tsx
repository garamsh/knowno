"use client";

import { useState } from "react";

import { SettingsGroup } from "@/design/settings-list";
import { useWide } from "@/design/use-wide";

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
import {
  ChatGptCreatePicture,
  ChatGptFieldsPicture,
  ContinuePicture,
  MenuPicture,
} from "./pictures";
import { CHATGPT_URL, MCP_SERVER_URL, WEB_APP_URL, words } from "./words";

const Say = ({ children }: { children: string }) => (
  <p className="text-body break-keep">
    <Marked words={children} />
  </p>
);

/** ChatGPT is connected from a computer: its three steps on a wide page, where to go on a narrow one. */
export function ChatGptConnect() {
  const wide = useWide();
  const [notice, say] = useSaid();
  const { missed, open, check } = useChecking("ChatGPT", say);
  const [now, setNow] = useState(1);
  const state = (step: number): StepState =>
    step < now ? "done" : step === now ? "open" : "ahead";
  const back = (step: number) =>
    step < now
      ? () => {
          setNow(step);
        }
      : undefined;
  if (!wide) {
    return (
      <>
        <SettingsGroup label={words.computerTitle}>
          <div className="flex flex-col gap-3 px-4 py-5">
            <h2 className="text-settings-row font-semibold break-keep">{words.computerTitle}</h2>
            <p className="-mt-2 text-settings-note break-keep text-muted">{words.computerHow}</p>
            <Address shown={WEB_APP_URL.slice("https://".length)} />
            <button
              type="button"
              onClick={() => void copyText(WEB_APP_URL, words.addressCopied, say)}
              className={actClass}
            >
              {words.copyAddress}
            </button>
          </div>
        </SettingsGroup>
        {notice}
      </>
    );
  }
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
        <Step number={2} state={state(2)} title={words.addStep("ChatGPT")} back={back(2)}>
          <div>
            <Say>{words.gptMenu}</Say>
            <MenuPicture add="Add" pick="Add custom MCP server" />
          </div>
          <div className="mt-2">
            <Say>{words.gptFields}</Say>
            <ChatGptFieldsPicture />
          </div>
          <div className="mt-2">
            <Say>{words.gptCreate}</Say>
            <ChatGptCreatePicture />
          </div>
          <a
            href={CHATGPT_URL}
            target="_blank"
            rel="noopener noreferrer"
            onClick={() => {
              open();
              setNow(3);
            }}
            className={`${actClass} mt-2`}
          >
            {words.openAi("ChatGPT")}
          </a>
        </Step>
        <Step number={3} state={state(3)} title={words.loginStep} last>
          <div>
            <Say>{words.gptContinue}</Say>
            <ContinuePicture />
          </div>
          <Say>{words.gptConnect}</Say>
          {missed && <NotYet />}
          <button type="button" onClick={check} className={`${actClass} mt-2`}>
            {words.check}
          </button>
        </Step>
      </ol>
      {notice}
    </>
  );
}
