import { SettingsGroup, settingsRowClass } from "@/design/settings-list";

/**
 * The `mcp` Edge Function on the project's custom domain, which Claude and ChatGPT connect to
 * (ADR 0133), which the function's `CUSTOM_DOMAINS` lists.
 */
const MCP_SERVER_URL = "https://api.knowno.app/functions/v1/mcp";

const ways = [
  {
    title: "Claude에 연결하는 방법",
    words: "커넥터 설정에서 커스텀 커넥터를 추가하고 서버 주소를 넣은 뒤 알아몰라로 로그인해요",
  },
  {
    title: "ChatGPT에 연결하는 방법",
    words:
      "chatgpt.com/plugins에서 커스텀 MCP 서버를 추가하고 서버 주소를 넣은 뒤 알아몰라로 로그인해요",
  },
];

/**
 * "AI 연결": the MCP server's address and how to add it in Claude and in ChatGPT, each opening
 * under its title (ADR 0126). It needs no server. On 무료 [locked] replaces them with one line, the
 * phone's (`mcp.md` §Plan gate).
 */
export function AiConnection({ locked = false }: { locked?: boolean }) {
  if (locked) {
    return (
      <SettingsGroup label="AI 연결">
        <p className={settingsRowClass}>플러스에서 쓸 수 있어요</p>
      </SettingsGroup>
    );
  }
  return (
    <SettingsGroup
      label="AI 연결"
      note="연결한 AI는 노트와 카드를 읽고, 추가하고, 고치고, 지울 수 있어요. 연결할 수 있는 AI의 수와 기능은 각 서비스의 요금제에 따라 달라요."
    >
      <div className="flex min-h-settings-row flex-col justify-center px-4 py-3">
        <p className="text-settings-row">서버 주소</p>
        <p className="text-settings-note break-all text-muted select-all">{MCP_SERVER_URL}</p>
      </div>
      {ways.map(({ title, words }) => (
        <details key={title}>
          <summary className={`pressable cursor-pointer ${settingsRowClass}`}>{title}</summary>
          <p className="px-4 pb-3 text-settings-note break-keep text-muted">{words}</p>
        </details>
      ))}
    </SettingsGroup>
  );
}
