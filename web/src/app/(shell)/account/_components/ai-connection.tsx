"use client";

import { useEffect, useState } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { Notice } from "@/design/notice";
import { SettingsGroup, settingsRowClass } from "@/design/settings-list";

/**
 * The `mcp` Edge Function on the project's custom domain, which Claude and ChatGPT connect to
 * (ADR 0133), which the function's `CUSTOM_DOMAINS` lists.
 */
const MCP_SERVER_URL = "https://api.knowno.app/functions/v1/mcp";

/** The name Claude's add-connector window is filled in with. */
const CONNECTOR_NAME = "알아몰라";

/** Claude's add-connector window, filled in with the name and the server's address. */
const CLAUDE_CONNECT_URL =
  "https://claude.ai/customize/connectors?modal=add-custom-connector" +
  `&connectorName=${encodeURIComponent(CONNECTOR_NAME)}` +
  `&connectorUrl=${encodeURIComponent(MCP_SERVER_URL)}`;

/** How to add the server in Claude by hand. */
const CLAUDE_BY_HAND =
  "claude.ai/customize/connectors를 열고 오른쪽 위 추가에서 커스텀 커넥터 추가를 골라요.\n서버 URL 칸에 서버 주소를 붙여 넣고 계속을 눌러요.\n직접 추가하는 커넥터에는 확인 안내가 나와요.\n확인 후 추가를 눌러요.\n추가한 뒤 연결을 누르고 알아몰라로 로그인해요.";

/** How to add the server in ChatGPT. */
const CHATGPT_HOW =
  "컴퓨터에서만 연결할 수 있어요.\nchatgpt.com/plugins의 더하기에서 Add custom MCP server를 골라요.\n이름을 적고 Server URL 칸에 서버 주소를 붙여 넣은 뒤, 확인란에 체크하고 Create as a plugin을 눌러요.\nContinue to 알아몰라를 누르고 로그인해요.\n알아몰라에서 연결을 눌러요.";

const howClass = "px-4 pb-3 text-settings-note break-keep whitespace-pre-line text-muted";

/**
 * "AI 연결": the MCP server's address, which a press copies, and how to add it in Claude and in
 * ChatGPT, each opening under its title (ADR 0126). It needs no server. On 무료 [locked] replaces
 * them with one line, the phone's (`mcp.md` §Plan gate).
 */
export function AiConnection({ locked = false }: { locked?: boolean }) {
  const [said, setSaid] = useState<{ words: string } | null>(null);
  useEffect(() => {
    if (said === null) return;
    // The phone's snack bar stays four seconds.
    const timer = setTimeout(() => {
      setSaid(null);
    }, 4000);
    return () => {
      clearTimeout(timer);
    };
  }, [said]);
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(MCP_SERVER_URL);
      setSaid({ words: "서버 주소를 복사했어요" });
    } catch {
      setSaid({ words: "서버 주소를 복사하지 못했어요. 다시 시도해 주세요." });
    }
  };
  if (locked) {
    return (
      <SettingsGroup label="AI 연결">
        <p className={settingsRowClass}>플러스에서 쓸 수 있어요</p>
      </SettingsGroup>
    );
  }
  return (
    <>
      <SettingsGroup
        label="AI 연결"
        note="연결한 AI는 노트와 카드를 읽고, 추가하고, 고치고, 지울 수 있어요. 연결할 수 있는 AI의 수와 기능은 각 서비스의 요금제에 따라 달라요."
      >
        <button
          type="button"
          onClick={() => void copy()}
          className={`pressable cursor-pointer ${settingsRowClass}`}
        >
          <span className="flex min-w-0 flex-1 flex-col">
            <span>서버 주소</span>
            <span className="text-settings-note break-all text-muted">{MCP_SERVER_URL}</span>
          </span>
          <AppIcon name="copy" className="size-6 text-muted" />
        </button>
        <details>
          <summary className={`pressable cursor-pointer ${settingsRowClass}`}>
            Claude에 연결하는 방법
          </summary>
          <div className="px-4 pb-3">
            <a
              href={CLAUDE_CONNECT_URL}
              target="_blank"
              rel="noopener noreferrer"
              className={`${buttonClass("primary")} w-full`}
            >
              Claude에 연결하기
            </a>
          </div>
          <p className={howClass}>
            확인 창에서 계속, 확인 후 추가를 차례로 눌러요. 그다음 연결을 누르고 알아몰라로
            로그인해요.
          </p>
          <p className={howClass}>{`직접 추가하려면\n${CLAUDE_BY_HAND}`}</p>
        </details>
        <details>
          <summary className={`pressable cursor-pointer ${settingsRowClass}`}>
            ChatGPT에 연결하는 방법
          </summary>
          <p className={howClass}>{CHATGPT_HOW}</p>
        </details>
      </SettingsGroup>
      {said && (
        <div className="pointer-events-none fixed inset-x-gutter bottom-[calc(var(--spacing-tab-bar)+max(1rem,env(safe-area-inset-bottom))+0.5rem)] z-20 flex justify-center lg:bottom-6">
          <Notice said={said.words} />
        </div>
      )}
    </>
  );
}
