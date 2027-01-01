/**
 * The words of AI 연결, the phone's (`app/lib/l10n/app_ko.arb`, the `ai*` keys), kept in one place:
 * they follow what Claude's and ChatGPT's own screens say, which change on their own. What stands
 * between `**` is what is pressed there, drawn in bold.
 */

/** The `mcp` Edge Function on the project's custom domain, which Claude and ChatGPT connect to. */
export const MCP_SERVER_URL = "https://api.knowno.app/functions/v1/mcp";

/** The name Claude's add-connector window is filled in with. */
export const CONNECTOR_NAME = "알아몰라";

/** Claude's add-connector window, filled in with the name and the server's address. */
export const CLAUDE_CONNECT_URL =
  "https://claude.ai/customize/connectors?modal=add-custom-connector" +
  `&connectorName=${encodeURIComponent(CONNECTOR_NAME)}` +
  `&connectorUrl=${encodeURIComponent(MCP_SERVER_URL)}`;

/** Claude's connectors, where one is added by hand. */
export const CLAUDE_CONNECTORS_URL = "https://claude.ai/customize/connectors";

export const CHATGPT_URL = "https://chatgpt.com/plugins";

/** Where a computer opens AI 연결 for ChatGPT. */
export const WEB_APP_URL = "https://knowno.app";

export const words = {
  connected: "연결한 AI",
  listFailed: "연결 목록을 불러오지 못했어요",
  retry: "다시 시도",
  pickClaude: "Claude 무료 요금제로도 연결할 수 있어요",
  pickChatGpt: "컴퓨터에서 연결할 수 있어요",
  plusTitle: "AI로 카드를 만들어 볼까요?",
  plusLine: "플러스를 구독하면 쓸 수 있어요",
  close: "닫기",
  connectTitle: (ai: string) => `${ai} 연결`,
  claudeWindow: "누르면 Claude에서 확인 창이 열려요",
  checkAddress: "주소를 확인하고 **계속**을 눌러요",
  filledNote: "링크로 채운 주소라는 확인 안내가 함께 나와요",
  confirmAdd: "**확인 후 추가**를 눌러요",
  signIn: "**연결**을 누르고 알아몰라로 로그인해요",
  onceMore: "알아몰라에서 **연결**을 한 번 더 눌러요",
  connectClaude: "Claude에 연결하기",
  notYet: "아직 연결되지 않았어요. 마지막 연결까지 눌렀는지 봐 주세요",
  alreadyAdded: "이미 추가했다면 Claude의 플러그인 화면에서 알아몰라의 **연결**을 눌러요",
  check: "연결 확인",
  reopenClaude: "Claude 다시 열기",
  byHandLink: "창이 안 열리면 직접 추가하기",
  byHandTitle: "직접 추가하기",
  copyStep: "주소 복사하기",
  copyAddress: "주소 복사",
  addressCopied: "주소를 복사했어요",
  copyFailed: "복사하지 못했어요. 다시 시도해 주세요.",
  addStep: (ai: string) => `${ai}에 추가하기`,
  menuPick: "오른쪽 위 **추가**에서 **커스텀 커넥터 추가**를 골라요",
  paste: "**서버 URL** 칸에 주소를 붙여 넣고 **계속**을 눌러요",
  warningNote: "직접 추가하는 커넥터에는 노란 확인 안내가 나와요",
  openAi: (ai: string) => `${ai} 열기`,
  ifMissing: "안 보이면 컴퓨터에서 추가해 주세요",
  loginStep: "알아몰라로 로그인하기",
  loginClaude: "Claude에서 **연결**을 누르고 로그인해요",
  gptMenu: "**Add**를 누르고 **Add custom MCP server**를 골라요",
  gptFields: "**Name**에 알아몰라, **Server URL**에 주소를 넣어요",
  gptCreate: "안내를 읽고 체크한 뒤 **Create as a plugin**을 눌러요",
  gptContinue: "**Continue to 알아몰라**를 누르고 로그인해요",
  gptConnect: "알아몰라에서 **연결**을 눌러요",
  computerTitle: "컴퓨터에서 연결해 주세요",
  computerHow: "아래 주소에 들어가 설정에서 AI 연결을 열어요",
  linked: (ai: string) => `${ai}와 연결됐어요`,
  connectedOn: (day: string) => `${day}에 연결했어요`,
  cut: "끊기",
  cutNamed: (name: string) => `${name} 연결 끊기`,
  cutTitle: (name: string) => `${name} 연결을 끊을까요?`,
  cutWhere: (name: string) => `${name}의 커넥터에서도 알아몰라를 지워 주세요`,
  cutConfirm: "연결 끊기",
  cutFailed: "연결을 끊지 못했어요. 다시 시도해 주세요.",
  sayHeader: (name: string) => `${name}에서 이렇게 말해 보세요`,
  sayMake: "이 내용으로 카드 만들어 줘",
  sayPick: "이 글에서 외울 것만 카드로 만들어 줘",
  sayAdd: (note: string) => `${note} 노트에 카드를 더해 줘`,
  sayFix: (note: string) => `${note} 노트에서 틀린 곳을 고쳐 줘`,
  copy: (said: string) => `${said} 복사`,
  copied: "복사했어요",
  more: "더 연결하기",
};
