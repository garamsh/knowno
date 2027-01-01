import { createHash } from "node:crypto";
import { existsSync } from "node:fs";
import path from "node:path";

import { cleanup, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { render } from "@/testing/render";
import { typeSizesOf } from "@/testing/type-sizes";

import DecemberPrivacyPage from "../(legal)/privacy/2026-12-22/page";
import PublishedPrivacyPage from "../(legal)/privacy/2027-01-04/page";
import PrivacyPage from "../(legal)/privacy/page";
import NovemberTermsPage from "../(legal)/terms/2026-11-30/page";
import PublishedTermsPage from "../(legal)/terms/2027-01-04/page";
import TermsPage from "../(legal)/terms/page";

/**
 * The headings issue #86 requires of each document, in the order they appear, and the date each
 * takes effect, which a change to that document moves (issue #373 moved the terms').
 */
const documents = [
  {
    name: "the privacy policy",
    page: PrivacyPage,
    title: "개인정보 처리방침",
    effectiveDate: "2027년 1월 2일",
    effectiveSentence: "이 개인정보 처리방침은 2027년 1월 2일부터 시행합니다.",
    headings: [
      "수집하는 개인정보 항목과 수집 방법",
      "개인정보의 이용 목적",
      "보유 기간과 파기",
      "개인정보의 제3자 제공",
      "개인정보 처리의 위탁",
      "개인정보의 국외 이전",
      "이용자의 권리와 행사 방법",
      "자동으로 수집되는 정보와 쿠키",
      "개인정보의 안전성 확보 조치",
      "개인정보 보호 문의처",
      "시행일과 변경",
    ],
  },
  {
    name: "the terms of service",
    page: TermsPage,
    title: "이용약관",
    effectiveDate: "2027년 1월 2일",
    effectiveSentence: "이 약관은 2027년 1월 2일부터 시행합니다.",
    headings: [
      "서비스",
      "계정과 로그인",
      "이용자의 콘텐츠와 이용 허락",
      "공개 공유, 신고와 차단, 금지 콘텐츠",
      "AI로 만든 카드",
      "플러스 요금제와 구독",
      "환불과 청약철회",
      "서비스의 변경과 중단",
      "계정 삭제",
      "면책과 책임의 제한",
      "준거법과 관할",
      "문의처",
      "시행일",
    ],
  },
] as const;

describe.each(documents)("$name", ({ page, title, effectiveDate, effectiveSentence, headings }) => {
  it("is titled, states its effective date, and names the contact", async () => {
    await render(page, {});

    expect(screen.getByRole("heading", { level: 1, name: title })).toBeInTheDocument();
    expect(screen.getByText(`시행일 ${effectiveDate}`)).toBeInTheDocument();
    expect(screen.getByText(effectiveSentence)).toBeInTheDocument();
    for (const link of screen.getAllByRole("link", { name: "sauce@garam.sh" })) {
      expect(link).toHaveAttribute("href", "mailto:sauce@garam.sh");
    }
    expect(screen.getAllByRole("link", { name: "sauce@garam.sh" }).length).toBeGreaterThan(0);
  });

  it("draws in three sizes, the title, the body and the caption, its section headings in the body's", async () => {
    await render(page, {});

    expect(screen.getAllByRole("heading", { level: 2 }).length).toBeGreaterThan(0);
    expect(typeSizesOf(document.body)).toEqual([13, 16, 26]);
  });

  it("carries every required section, each a heading its table of contents links to", async () => {
    await render(page, {});

    const sections = screen
      .getAllByRole("heading", { level: 2 })
      .filter((heading) => heading.id !== "toc");
    expect(sections.map((heading) => heading.textContent)).toEqual(headings);

    const toc = within(screen.getByRole("navigation", { name: "목차" }));
    for (const heading of sections) {
      expect(toc.getByRole("link", { name: heading.textContent })).toHaveAttribute(
        "href",
        `#${heading.id}`,
      );
    }
  });
});

describe.each([
  { name: "the privacy policy", page: PrivacyPage, changes: "시행일과 변경" },
  { name: "the terms of service", page: TermsPage, changes: "시행일" },
])("$name, on its voice", ({ page, changes }) => {
  it("ends its sentences in 합쇼체 and none in 해요체, and lists that among the changes", async () => {
    await render(page, {});

    const text = document.body.textContent;
    expect(text).toMatch(/니다(?![가-힣])/);
    expect(text).not.toMatch(/요(?![가-힣])/);
    expect(
      within(screen.getByRole("region", { name: changes })).getByText(
        "글 전체의 말투를 격식 있는 말투로 바꿨습니다. 말투만 바꾼 곳은 뜻이 같습니다.",
      ),
    ).toBeInTheDocument();
  });
});

describe("the privacy policy, on a refund", () => {
  it("lists checking the use since the payment among the purposes", async () => {
    await render(PrivacyPage, {});

    expect(
      within(screen.getByRole("region", { name: "개인정보의 이용 목적" })).getByText(
        "플러스 환불 요청을 처리하기 위해 결제 이후의 서비스 이용 기록을 확인합니다.",
      ),
    ).toBeInTheDocument();
  });
});

describe("the privacy policy, on fixing and pasting with AI", () => {
  it("names what is sent and the purpose", async () => {
    await render(PrivacyPage, {});

    expect(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    ).toHaveTextContent(
      "AI로 카드를 만들거나 고칠 때 보내는 내용: 고칠 카드, 고쳐 달라고 적은 글, 카드를 더 만들려고 직접 적은 글입니다. 이때 적은 글은 서버에 저장하지 않습니다.",
    );
    expect(screen.getByRole("region", { name: "개인정보의 국외 이전" })).toHaveTextContent(
      "카드 고치기: 고칠 카드, 요청 글, 카드를 더 만들 때 직접 적은 글이나 보낸 사진",
    );
    expect(screen.getByRole("region", { name: "개인정보의 국외 이전" })).toHaveTextContent(
      "사진이나 PDF로 카드 만들기: 고른 사진, PDF에서 고른 쪽을 바꾼 사진",
    );
    expect(screen.getByRole("region", { name: "개인정보의 국외 이전" })).not.toHaveTextContent(
      "글로 카드 만들기",
    );
    expect(screen.getByRole("region", { name: "개인정보의 이용 목적" })).toHaveTextContent(
      "요청대로 카드를 고치고, 직접 적은 글로 카드를 더 만듭니다.",
    );
  });
});

describe("the privacy policy, on who receives what AI fixing and pasting send", () => {
  it("names the text and the card to fix for OpenRouter and the model providers", async () => {
    await render(PrivacyPage, {});

    const processors = screen.getByRole("region", { name: "개인정보 처리의 위탁" });
    expect(processors).toHaveTextContent("OpenRouter: 사진 추출, 카드 고치기, 말랑이와");
    const overseas = screen.getByRole("region", { name: "개인정보의 국외 이전" });
    expect(overseas).toHaveTextContent("카드로 만들 사진과 글, 고칠 카드, 말랑이의 내용을");
    expect(overseas).toHaveTextContent(
      "사진이나 PDF로 카드를 만들거나 카드를 고치거나 말랑이를 쓰지 않으면 그 사진, 글, 고칠 카드와 대화는",
    );
  });
});

describe("the privacy policy, on not counting a photo twice", () => {
  it("says the value computed from a photo is kept a day", async () => {
    await render(PrivacyPage, {});

    expect(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    ).toHaveTextContent(
      "같은 사진을 두 번 세지 않고, 다시 읽을 때 같은 사진인지 확인하려고, 사진에서 계산한 값을 하루 동안 두었다가 지웁니다. 이 값으로 사진을 되살릴 수는 없습니다. 백업에는 60일쯤 남을 수 있습니다.",
    );
  });
});

describe("the terms of service", () => {
  it("states that the amounts differ by plan and the app tells them, naming no number", async () => {
    await render(TermsPage, {});

    const ai = within(screen.getByRole("region", { name: "AI로 만든 카드" }));
    expect(
      ai.getByText("AI 기능을 쓸 수 있는 횟수와 양은 요금제마다 다르고, 앱에서 알려 드립니다."),
    ).toBeInTheDocument();
  });
});

describe("the privacy policy, on reporting a card AI made", () => {
  it("says the card is received with the report, and why", async () => {
    await render(PrivacyPage, {});

    expect(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    ).toHaveTextContent("AI로 만든 카드를 신고하면 그 카드 한 장의 내용도 함께 받습니다.");
    expect(screen.getByRole("region", { name: "개인정보의 이용 목적" })).toHaveTextContent(
      "AI로 만든 카드의 신고를 받아 확인합니다.",
    );
  });
});

describe("the terms of service, on who may join and how", () => {
  it("lets in from 14, by an emailed code or Google, and by Apple on iOS and the web", async () => {
    await render(TermsPage, {});

    const account = within(screen.getByRole("region", { name: "계정과 로그인" }));
    expect(account.getByText("만 14세 이상만 가입할 수 있습니다.")).toBeInTheDocument();
    expect(
      account.getByText(
        "서비스는 로그인해야 쓸 수 있습니다. 이메일로 받은 코드나 Google 계정으로 로그인하고, iOS 앱과 웹에서는 Apple 계정으로도 로그인할 수 있습니다.",
      ),
    ).toBeInTheDocument();
  });
});

describe("the privacy policy, on a public note's subject and how many use it", () => {
  it("says both are shown, the count from 10 and never who", async () => {
    await render(PrivacyPage, {});

    for (const [region, sentence] of [
      [
        "수집하는 개인정보 항목과 수집 방법",
        "노트를 공개할 때 고르는 과목과 적는 설명, 표시 이름, 신고할 때 고른 사유",
      ],
      [
        "개인정보의 이용 목적",
        "공개 노트를 몇 명이 쓰고 있는지 가져온 기록으로 세어, 10명 이상이면 그 수를 목록에 보여 줍니다.",
      ],
      [
        "개인정보의 제3자 제공",
        "노트를 공개하면 그 노트의 이름, 과목, 설명, 카드와 내 표시 이름이 로그인한 모든 이용자에게 보입니다. 10명 이상이 쓰고 있으면 쓰는 사람 수도 보입니다. 누가 쓰는지는 보이지 않습니다.",
      ],
    ] as const)
      expect(screen.getByRole("region", { name: region })).toHaveTextContent(sentence);
  });
});

describe("the privacy policy, on compensation", () => {
  it("lists finding who to compensate among the purposes", async () => {
    await render(PrivacyPage, {});

    expect(screen.getByRole("region", { name: "개인정보의 이용 목적" })).toHaveTextContent(
      "서비스에 문제가 생겼을 때, 이용 기록으로 그때 쓰던 사람을 찾아 보상합니다.",
    );
  });
});

describe("the terms of service, for the paid plan", () => {
  it("says 플러스 renews automatically until cancelled, and where it is cancelled", async () => {
    await render(TermsPage, {});

    const plus = within(screen.getByRole("region", { name: "플러스 요금제와 구독" }));
    // A row of the list holds more than the phrase asserted, so these match by presence.
    expect(
      plus.getByText(/해지하기 전까지 매 결제 주기가 끝날 때 같은 가격으로 자동으로 갱신/),
    ).toBeInTheDocument();
    expect(
      plus.getByText(/iOS에서는 App Store, Android에서는 Google Play에서 구매하고/),
    ).toBeInTheDocument();
    expect(
      plus.getByText(/구매한 앱 스토어\(App Store 또는 Google Play\)를 통해 처리됩니다/),
    ).toBeInTheDocument();
    expect(plus.getByText(/가격을 바꾸면 적용하기 전에/)).toBeInTheDocument();
    expect(plus.getByText(/환불해서 플러스가 끝나면 무료 요금제로/)).toBeInTheDocument();
  });

  it("cites 전자상거래법 제17조 for 청약철회 and claims no exclusion of it", async () => {
    await render(TermsPage, {});

    const refund = screen.getByRole("region", { name: "환불과 청약철회" });
    expect(refund).toHaveTextContent("이하 “전자상거래법”");
    expect(refund).toHaveTextContent("전자상거래법 제17조 제1항");
    expect(refund).toHaveTextContent("제17조 제3항");
    expect(refund).not.toHaveTextContent(/제17조 제2항|제17조 제6항|Paddle/);
  });

  it("states what is refunded, in full or by the time left, and whom to ask in each store", async () => {
    await render(TermsPage, {});

    const refund = screen.getByRole("region", { name: "환불과 청약철회" });
    for (const sentence of [
      "이미 결제한 기간이 끝날 때까지 플러스를 쓸 수 있습니다.",
      "환불하면 플러스는 바로 끝납니다.",
      "결제한 날부터 7일 안에 사진이나 PDF로 카드를 만들지 않았으면 전액을 환불합니다. 월간, 연간, 갱신 결제 모두 같습니다.",
      "월간은 남은 기간만큼 환불합니다.",
      "연간도 남은 기간만큼 환불합니다. 예를 들어 49,000원을 내고 60일을 썼으면 40,945원을 환불합니다. 날로 계산한 값이며, Google의 계산과 원 단위로 다를 수 있습니다. 위약금은 받지 않습니다.",
      "Google Play에서 산 플러스는 sauce@garam.sh로 주문 번호를 보내 요청합니다.",
      "환불은 Apple이 처리하고, 승인 여부와 금액도 Apple이 정합니다.",
      "reportaproblem.apple.com",
      "이 조항은 법이 정한 이용자의 권리를 줄이지 않습니다.",
    ])
      expect(refund).toHaveTextContent(sentence);
  });
});

describe("the privacy policy, on RevenueCat and the country", () => {
  it("says RevenueCat may guess the country from the IP address", async () => {
    await render(PrivacyPage, {});

    expect(screen.getByRole("region", { name: "개인정보 처리의 위탁" })).toHaveTextContent(
      "RevenueCat은 IP 주소로 나라를 짐작할 수 있습니다.",
    );
  });
});

describe("the privacy policy", () => {
  it("names RevenueCat as a processor with what it receives, and Apple and Google as the stores a payment goes through, collecting their own data", async () => {
    await render(PrivacyPage, {});

    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    expect(processors.getByText(/^RevenueCat: .*구독 상태/)).toBeInTheDocument();
    // Apple is a processor for its sign-in alone, not for a purchase.
    expect(processors.getByText(/^Apple: /)).not.toHaveTextContent(/구매|결제/);
    const sharing = within(screen.getByRole("region", { name: "개인정보의 제3자 제공" }));
    expect(
      sharing.getByText(/결제는 구매한 앱 스토어\(App Store 또는 Google Play\)를 통해 처리되고/),
    ).toBeInTheDocument();
    expect(sharing.getByText(/Apple ID나 Google 계정과 결제 수단 정보를/)).toBeInTheDocument();
    expect(
      sharing.getByText(
        /운영자는 결제 수단 정보를 받지 않습니다\. Google Play에서 산 플러스의 환불을 처리할 때 주문 번호와 구매자 이메일을 확인할 수 있습니다\./,
      ),
    ).toBeInTheDocument();
    expect(processors.queryByText(/^Google Play:/)).not.toBeInTheDocument();
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    expect(
      overseas.getByText(/^RevenueCat\(revenuecat\.com\): 미국에 저장합니다/),
    ).toBeInTheDocument();
    expect(screen.queryByText(/Paddle/)).not.toBeInTheDocument();
  });

  it("names Resend, OpenRouter and Anthropic as processors, each with its country abroad", async () => {
    await render(PrivacyPage, {});

    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    for (const name of ["Resend", "OpenRouter", "Anthropic"]) {
      expect(processors.getByText(new RegExp(`^${name}: `))).toBeInTheDocument();
      expect(
        overseas.getByText(new RegExp(`^${name}\\(${name.toLowerCase()}\\.(com|ai)\\): 미국`)),
      ).toBeInTheDocument();
    }
  });

  it("names Google and OpenAI as possible AI providers for photo cards and 말랑이 through OpenRouter", async () => {
    await render(PrivacyPage, {});

    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    // A row of the list holds more than the phrase asserted, so these match by presence.
    for (const name of ["Google", "OpenAI"]) {
      expect(
        processors.getByText(
          new RegExp(
            `^${name}: .*고른 AI 모델에 따라 OpenRouter를 거쳐 .*카드 내용 읽기, 카드 고치기와 말랑이`,
          ),
        ),
      ).toBeInTheDocument();
      expect(
        overseas.getByText(
          new RegExp(`^${name}\\(${name.toLowerCase()}\\.com\\): 미국 .*OpenRouter를 거쳐`),
        ),
      ).toBeInTheDocument();
    }
  });

  it("sends all AI content through OpenRouter, and Claude's to Anthropic or Google", async () => {
    await render(PrivacyPage, {});

    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    // A row or paragraph holds more than the phrase asserted, so these match by presence.
    expect(processors.getByText(/^Anthropic: .*OpenRouter를 거쳐/)).toBeInTheDocument();
    expect(
      overseas.getByText(/^Anthropic\(anthropic\.com\): .*OpenRouter를 거쳐/),
    ).toBeInTheDocument();
    expect(
      overseas.getByText(/^Google\(google\.com\): .*Claude.*Google이 받아 처리할 수 있습니다/),
    ).toBeInTheDocument();
    expect(overseas.getByText(/^AI에 보내는 내용은 모두 OpenRouter로 보내고/)).toBeInTheDocument();
    expect(overseas.getByText(/OpenRouter와 AI 모델 제공자에게 가지 않고/)).toBeInTheDocument();
  });

  it("says requests go straight to the server, and through Cloudflare only to stop an attack", async () => {
    await render(PrivacyPage, {});

    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    expect(
      processors.getByText(
        "Cloudflare: 알아몰라의 인터넷 주소를 서버로 연결하는 안내(DNS). 그리고 공격을 막아야 할 때 앱과 웹의 요청을 대신 받아 서버로 전달하고 HTTPS 암호화 연결을 처리",
      ),
    ).toBeInTheDocument();
    expect(
      overseas.getByText(
        "Cloudflare(cloudflare.com): 미국 회사입니다. 평소에는 앱과 웹의 요청이 Cloudflare를 거치지 않고 한국의 서버로 바로 갑니다. 공격으로부터 서비스를 지켜야 할 때는 그동안만 요청이 전 세계에 있는 Cloudflare의 네트워크를 거쳐 서버로 갑니다. 그때는 HTTPS 연결이 Cloudflare에서 풀리므로 로그인 세션과 주고받는 내용(계정 정보, 노트, 카드, 학습 기록, 사진)이 지나갑니다.",
      ),
    ).toBeInTheDocument();
  });

  it("says access records stay in the session and logs, and how long deleted data stays in copies", async () => {
    await render(PrivacyPage, {});

    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    expect(
      items.getByText(
        "접속 기록: 로그인하고 서비스를 쓰는 동안 인터넷 주소(IP 주소)와 기기, 브라우저나 앱의 종류를 알려 주는 정보(user agent)가 로그인 세션과 서버 로그에 남습니다.",
      ),
    ).toBeInTheDocument();
    const purposes = within(screen.getByRole("region", { name: "개인정보의 이용 목적" }));
    expect(
      purposes.getByText(
        "IP 주소로 지나치게 많은 로그인 시도를 막고, 접속 기록으로 로그인과 서비스가 제대로 동작하는지 확인합니다.",
      ),
    ).toBeInTheDocument();
    const retention = within(screen.getByRole("region", { name: "보유 기간과 파기" }));
    // A paragraph or row holds more than the sentence asserted, so these match by presence.
    expect(
      retention.getByText(
        /데이터베이스 백업에는 지운 정보가 길게는 60일쯤, 서버에 두었던 사진과 음성은 지운 뒤에도 복구용 사본으로 30일쯤 더 남았다가 자동으로 지워집니다./,
      ),
    ).toBeInTheDocument();
    expect(
      retention.getByText(
        /말랑이에게 보낸 사진은 .*지운 사진의 복구용 사본은 30일쯤 뒤에 자동으로 지워집니다.$/,
      ),
    ).toBeInTheDocument();
    expect(
      retention.getByText(
        "로그인 세션에 남은 접속 기록은 그 기기에서 로그아웃하거나 계정을 삭제할 때까지 남습니다. 인터넷이 끊긴 채 로그아웃했거나, 앱만 지웠거나, 외부 앱을 연결했으면 계정을 삭제할 때까지 남을 수 있습니다. 서버 로그에 남은 접속 기록은 최대 7일 동안 남은 뒤 삭제됩니다.",
      ),
    ).toBeInTheDocument();
  });

  it("says card photos and sounds are stored on the server, at AWS in Seoul, and how long they stay", async () => {
    await render(PrivacyPage, {});

    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    // A row or paragraph holds more than the sentence asserted, so these two match by presence.
    expect(
      items.getByText(
        /^사진과 음성: .*카드나 노트에 붙인 사진과 음성은 거기서 보고 들을 수 있게 서버에 저장합니다[.] 사진과 음성은 카드를 만들고, 말랑이가 읽고, 카드와 노트에 보여 주는 데만 씁니다[.]$/,
      ),
    ).toBeInTheDocument();
    const retention = within(screen.getByRole("region", { name: "보유 기간과 파기" }));
    expect(
      retention.getByText(
        "카드나 노트에 붙인 사진과 음성은 거기서 빼거나 그 카드나 노트를 지우면 지우고, 계정을 삭제하면 모두 지웁니다. 지우기 전에 로그아웃했거나 지우는 데 실패하면 계정을 삭제할 때까지 남을 수 있습니다. 지운 뒤에도 복구용 사본은 30일쯤 더 남았다가 자동으로 지워집니다.",
      ),
    ).toBeInTheDocument();
    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    expect(
      processors.getByText(
        "Amazon Web Services(AWS): 서버에 저장하는 사진과 음성, 데이터베이스 백업과 비밀 값 보관",
      ),
    ).toBeInTheDocument();
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    expect(
      overseas.getByText(
        "다음 회사들은 국외에서 개인정보를 처리하거나, 아래에 적은 때에 처리할 수 있습니다. 정보는 암호화된 네트워크(HTTPS)로 전송됩니다. AWS에 맡긴 사진과 음성, 백업과 비밀 값은 한국(서울 리전)에 보관합니다.",
      ),
    ).toBeInTheDocument();
  });

  it("says what Apple sign-in receives, and names Apple as a processor with its country abroad", async () => {
    await render(PrivacyPage, {});

    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    expect(
      items.getByText(
        "Apple 로그인: iOS 앱과 웹에서 Apple 로그인을 하면 Apple이 전달하는 이메일 주소와 Apple 계정 식별자를 받습니다. 이름은 처음 로그인할 때 Apple이 전달하면 받아 저장합니다. “나의 이메일 가리기”를 고르면 실제 주소 대신 Apple이 만든 전달용 주소를 받습니다. 프로필 사진과 비밀번호는 받지 않습니다.",
      ),
    ).toBeInTheDocument();
    expect(items.getByText(/Google 로그인이나 Apple 로그인을 하거나/)).toBeInTheDocument();
    const processors = within(screen.getByRole("region", { name: "개인정보 처리의 위탁" }));
    expect(
      processors.getByText(
        "Apple: Apple 계정으로 로그인. 그리고 계정을 삭제할 때 Apple 로그인 연결 해제",
      ),
    ).toBeInTheDocument();
    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    expect(
      overseas.getByText(
        "Apple(apple.com): 미국 회사입니다. Apple 로그인을 할 때 이메일 주소, 이름과 Apple 계정 식별자가 로그인을 위해 오가고, 보관은 Apple의 정책을 따릅니다. iOS 앱에서 계정을 삭제할 때는 Apple 로그인 연결을 끊으려고 Apple이 준 일회용 확인 코드를 Apple에 보냅니다.",
      ),
    ).toBeInTheDocument();
    // A paragraph holds more than the sentence asserted, so this matches by presence.
    expect(
      overseas.getByText(/Apple 로그인을 쓰지 않으면 로그인 정보가 Apple과 오가지 않습니다[.]$/),
    ).toBeInTheDocument();
  });

  it("says what Google may handle at its sign-in, and that the service's use is counted", async () => {
    await render(PrivacyPage, {});

    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    // The row holds more than the sentence asserted, so this matches by presence.
    expect(
      items.getByText(
        /^로그인: .*Google 로그인을 할 때 Google의 로그인 화면과 라이브러리가 전화번호, 기기 식별자, IP 주소로 추정한 대략적인 위치 같은 정보를 처리할 수 있고, Google의 개인정보처리방침을 따릅니다[.]$/,
      ),
    ).toBeInTheDocument();
    const purposes = within(screen.getByRole("region", { name: "개인정보의 이용 목적" }));
    expect(
      purposes.getByText(
        "가입한 사람 수, 학습한 사람 수와 플러스를 구매하고 해지한 수를 세어 서비스가 얼마나 쓰이는지 확인합니다.",
      ),
    ).toBeInTheDocument();
  });

  it("lists each day's goal and done cards among the items, and showing what is often missed among the purposes", async () => {
    await render(PrivacyPage, {});

    const purposes = within(screen.getByRole("region", { name: "개인정보의 이용 목적" }));
    expect(
      purposes.getByText(
        "학습 기록(답한 때, 걸린 시간, “안다” 또는 “모른다”, 날마다의 목표 장수와 마친 장수)으로 무엇을 자주 틀리는지, 공부가 어떻게 이어지는지 보여 줍니다.",
      ),
    ).toBeInTheDocument();
    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    expect(
      items.getByText(
        "학습 기록: 카드마다 “안다” 또는 “모른다”로 답한 기록, 답한 시각, 카드를 본 시간, 날마다의 목표 장수와 마친 장수, 그리고 다음 복습일을 계산한 카드별 학습 상태입니다.",
      ),
    ).toBeInTheDocument();
  });

  it("lets in from 14", async () => {
    await render(PrivacyPage, {});

    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    // A paragraph holds more than the sentence asserted, so this matches by presence.
    expect(items.getByText(/만 14세 이상만 가입할 수 있습니다[.]$/)).toBeInTheDocument();
  });

  it("says the OpenRouter setting keeps content from training, and does not cover web search", async () => {
    await render(PrivacyPage, {});

    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    // A row of the list holds more than the phrase asserted, so these match by presence.
    expect(overseas.getByText(/모델 학습에 쓰는 곳으로는 보내지 않고/)).toBeInTheDocument();
    expect(overseas.getByText(/악용을 막으려고만 보관하는 곳으로만/)).toBeInTheDocument();
    expect(overseas.getByText(/이 설정은 웹 검색에는 적용되지 않습니다/)).toBeInTheDocument();
    expect(overseas.queryByText(/모델 학습에 쓸 수 있습니다/)).not.toBeInTheDocument();
  });

  it("says, as Exa's statement, that 말랑이's search terms may be used to improve Exa's products and train models", async () => {
    await render(PrivacyPage, {});

    const overseas = within(screen.getByRole("region", { name: "개인정보의 국외 이전" }));
    // A row of the list holds more than the phrase asserted, so this matches by presence.
    expect(
      overseas.getByText(
        /Exa는 받은 검색어를 제품과 기술을 개선하고 모델을 학습하는 데 쓴다고 안내하고 있어, 말랑이의 검색어도 그렇게 쓰일 수 있습니다/,
      ),
    ).toBeInTheDocument();
  });

  it("says a note is checked by rules before it is public, and that the operator may read it", async () => {
    await render(PrivacyPage, {});

    const sharing = within(screen.getByRole("region", { name: "개인정보의 제3자 제공" }));
    expect(
      sharing.getByText(
        "공개하려는 노트는 다른 이용자에게 보이기 전에 자동으로 검사합니다. 이름, 설명, 카드의 내용에 금칙어, 전화번호와 메신저 아이디 같은 연락처, 링크, 주민등록번호와 계좌번호가 있는지 정해 둔 규칙으로만 살펴보고, 걸린 노트는 공개되지 않거나 운영자가 확인할 때까지 기다립니다. 운영자는 확인하려고 그 노트의 내용을 볼 수 있습니다.",
      ),
    ).toBeInTheDocument();
  });

  it("gives account deletion an anchor and names both ways: the app's and, from knowno.app, the web's", async () => {
    await render(PrivacyPage, {});

    const way = document.getElementById("delete-account");
    expect(way).toHaveTextContent("앱의 계정 화면에서 “계정 삭제”를 하거나");
    expect(way).toHaveTextContent("웹에서 knowno.app에 로그인한 뒤 설정의 “계정 삭제”");
    // Control: it is the retention section's, which still says what is deleted.
    expect(
      within(screen.getByRole("region", { name: "보유 기간과 파기" })).getByText(
        /서버의 계정과 그 계정의 노트, 카드, 학습 기록, 시험 모드 설정, 하루 학습 시간, 표시 이름, 신고, 차단, 이용 기록이 모두 삭제됩니다/,
      ),
    ).toBe(way);
  });
});

describe("the legal documents, on making cards from a PDF", () => {
  it("say a PDF's chosen pages are sent as pictures and count against the limit", async () => {
    await render(PrivacyPage, {});

    const items = screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" });
    expect(items).toHaveTextContent("사진이나 PDF로 카드를 만든 시각과 장수,");
    expect(items).toHaveTextContent(
      "PDF로 카드를 만들 때는 고른 쪽을 기기에서 사진으로 바꿔 보내고, PDF 파일은 보내지 않습니다.",
    );
    expect(screen.getByRole("region", { name: "개인정보의 이용 목적" })).toHaveTextContent(
      "사진과 PDF에서 카드를 찾아 만들고, 이용 한도를 적용합니다.",
    );
    cleanup();

    await render(TermsPage, {});

    expect(document.body).toHaveTextContent(
      "사진이나 PDF로 카드를 만들면 AI 모델이 내용을 읽어 카드 후보를 만듭니다.",
    );
    expect(document.body).toHaveTextContent("사진과 PDF로 카드를 만드는 한도가 더 크고,");
  });
});

describe("the privacy policy, on the records kept after the account is deleted", () => {
  it("names the law, the periods and the items, and promises no deletion of all data", async () => {
    await render(PrivacyPage, {});

    const retention = screen.getByRole("region", { name: "보유 기간과 파기" });
    for (const sentence of [
      "다만 법에 따라 보관하는 기록과 아래에 적은 기록은 제외합니다.",
      "같은 법 시행령 제6조에 따라 계정을 삭제해도 다음 기간 동안 보관합니다.",
      "계약 또는 청약철회 등에 관한 기록: 5년",
      "대금결제 및 재화등의 공급에 관한 기록: 5년",
      "소비자의 불만 또는 분쟁처리에 관한 기록: 3년",
      "이 기록에는 계정 식별자, 이메일 주소, 주문 번호, 구매한 앱 스토어, 상품과 요금제, 결제한 날짜와 금액, 갱신, 만료, 환불 사실과 그 날짜, 알 수 있는 때에는 환불 금액, 환불이나 불만을 알리려고 보낸 메일이 들어갑니다.",
    ])
      expect(retention).toHaveTextContent(sentence);
    expect(screen.getByRole("region", { name: "이용자의 권리와 행사 방법" })).not.toHaveTextContent(
      "모든 데이터",
    );
  });
});

describe("the privacy policy, on the daily study time", () => {
  it("says the chosen time is stored, sets today's goal and is listed as a change", async () => {
    await render(PrivacyPage, {});

    const region = (name: string) => within(screen.getByRole("region", { name }));
    expect(
      region("수집하는 개인정보 항목과 수집 방법").getByText(
        "하루 학습 시간: 하루 학습 시간을 고르면 그 시간입니다.",
      ),
    ).toBeInTheDocument();
    expect(
      region("개인정보의 이용 목적").getByText("고른 하루 학습 시간으로 오늘의 목표를 계산합니다."),
    ).toBeInTheDocument();
    expect(
      region("시행일과 변경").getByText(
        "하루 학습 시간을 고르면 그 시간을 저장하고, 오늘의 목표를 계산하는 데 쓴다는 것을 더했습니다.",
      ),
    ).toBeInTheDocument();
  });
});

describe("the privacy policy, on exam mode and the records of an admin account", () => {
  it("says what exam mode stores and computes, and that an admin's records outlive the account", async () => {
    await render(PrivacyPage, {});

    const items = within(
      screen.getByRole("region", { name: "수집하는 개인정보 항목과 수집 방법" }),
    );
    expect(
      items.getByText("시험 모드: 시험 모드를 켤 때 정한 시험 날짜와 고른 노트입니다."),
    ).toBeInTheDocument();
    const purposes = within(screen.getByRole("region", { name: "개인정보의 이용 목적" }));
    expect(
      purposes.getByText("시험 날짜와 고른 노트로 그날까지 하루에 공부할 양을 계산합니다."),
    ).toBeInTheDocument();
    const retention = within(screen.getByRole("region", { name: "보유 기간과 파기" }));
    expect(
      retention.getByText(
        "관리자 계정으로 한 일의 기록은 누가 무엇을 바꿨는지 확인하려고 그 계정을 삭제해도 보관합니다.",
      ),
    ).toBeInTheDocument();
  });
});

describe("the privacy policy, on a service the user connects", () => {
  it("excepts it from providing nothing to third parties, and states what it may do and receive", async () => {
    await render(PrivacyPage, {});

    const sharing = within(screen.getByRole("region", { name: "개인정보의 제3자 제공" }));
    expect(
      sharing.getByText(
        "알아몰라는 이용자가 직접 연결한 서비스를 빼고는 개인정보를 제3자에게 제공하지 않습니다.",
      ),
    ).toBeInTheDocument();
    expect(
      sharing.getByText(
        "AI 연결에서 Claude나 ChatGPT 같은 서비스를 연결하면 그 서비스가 이용자의 노트와 카드를 읽고, 추가하고, 고치고, 지울 수 있고 이메일 주소와 계정 식별자를 받을 수 있습니다. 학습 기록은 보내지 않습니다. 이것은 이용자가 직접 고른 연결이고, 연결한 서비스가 받은 내용은 그 서비스의 처리방침에 따라 처리됩니다. 연결은 언제든 끊을 수 있습니다.",
      ),
    ).toBeInTheDocument();
  });
});

describe.each([
  {
    name: "the terms of service",
    page: TermsPage,
    published: PublishedTermsPage,
    latest: "/terms",
    path: "/terms/2027-01-04",
    changes: "시행일",
    earlier: "2026년 11월 30일",
    added: [
      "만 14세 이상만 가입할 수 있다는 것을 더했습니다.",
      "Google 계정으로만 로그인한다고 적었던 것을, 실제대로 이메일 코드, Google, Apple(iOS 앱과 웹)로 바꿨습니다.",
      "PDF로도 카드를 만들 수 있다는 것을 더했습니다.",
      "사진으로 만들 수 있는 양을 숫자로 적었던 것을 빼고, 요금제마다 쓸 수 있는 횟수와 양을 앱에서 알려 드린다고 바꿨습니다.",
      "결제한 기간이 끝나기 전에도 플러스를 그만두고 환불받을 수 있게 했습니다. 결제한 날부터 7일 안에 사진이나 PDF로 카드를 만들지 않았으면 전액을, 그 밖에는 남은 기간만큼 환불합니다. 환불하면 플러스는 바로 끝납니다. 운영자가 대신 해지할 수 없다고 적었던 것은 뺐습니다.",
      "환불 요청 방법을 바꿨습니다. Google Play에서 산 플러스는 운영자에게, App Store에서 산 플러스는 Apple에 요청합니다.",
      "이용을 시작한 부분은 청약철회를 할 수 없다고 적었던 것을 뺐습니다.",
      "결제를 구매한 앱 스토어가 판매자로서 처리한다고 적었던 것을, 앱 스토어를 통해 처리된다고 바로잡았습니다.",
      "글 전체의 말투를 격식 있는 말투로 바꿨습니다. 말투만 바꾼 곳은 뜻이 같습니다.",
    ],
    digest: "58fea10f81b1fd7d24f5bfac76593b8eed3874578953989ab41bd99f66d149bd",
  },
  {
    name: "the privacy policy",
    page: PrivacyPage,
    published: PublishedPrivacyPage,
    latest: "/privacy",
    path: "/privacy/2027-01-04",
    changes: "시행일과 변경",
    earlier: "2026년 12월 22일",
    added: [
      "AI에 보내는 내용을 OpenRouter 또는 Anthropic 중 한 곳으로 보낸다고 적었던 것을, 모두 OpenRouter를 거쳐 보낸다고 바꿨습니다.",
      "새로 생기는 AI 카드 고치기와 PDF로 카드 만들기를 위해, 그때 보내는 내용과 이용 목적, 그 내용을 받는 곳의 설명을 더했습니다.",
      "Anthropic은 직접 받는 것이 아니라 OpenRouter를 거쳐 받는다고 바꿨습니다.",
      "Anthropic의 AI 모델(Claude)은 Google도 받아 처리할 수 있다고 더했습니다.",
      "AI로 만든 카드를 신고할 때 받는 내용과 그 이용 목적을 더했습니다.",
      "앱과 웹의 요청이 늘 Cloudflare를 거친다고 적었던 것을, 평소에는 서버로 바로 가고 공격을 막아야 할 때만 거친다고 바꿨습니다. 이 연결은 시행일보다 먼저 바뀔 수 있습니다.",
      "IP 주소와 기기 정보가 남는다는 것과, 지운 정보가 백업과 복구용 사본에 얼마 동안 더 남는지를 더했습니다. 새로 모으는 것이 아니라 글에 빠져 있던 내용입니다.",
      "카드와 노트에 붙인 사진과 음성을 서버(AWS)에 저장한다는 것을 더했습니다. 새로 모으는 것이 아니라 글에 빠져 있던 내용입니다.",
      "서비스에 문제가 생겼을 때의 보상에 이용 기록을 쓴다는 목적을 더했습니다.",
      "학습 기록으로 무엇을 자주 틀리는지, 공부가 어떻게 이어지는지 보여 준다는 이용 목적을 더했습니다.",
      "날마다 공부할 목표 장수와 마친 장수를 저장합니다. 며칠 이어서 공부했는지 세는 데 씁니다.",
      "Apple 로그인으로 받는 정보와 Apple을 더했습니다. 새로 모으는 것이 아니라 글에 빠져 있던 내용입니다.",
      "가입한 사람 수, 학습한 사람 수와 플러스를 구매하고 해지한 수를 센다는 이용 목적을 더했습니다. 새로 모으는 것이 아니라 글에 빠져 있던 내용입니다.",
      "RevenueCat이 IP 주소로 나라를 짐작할 수 있다는 것을 더했습니다.",
      "Google 로그인을 할 때 Google이 처리할 수 있는 정보를 더했습니다. 새로 모으는 것이 아니라 글에 빠져 있던 내용입니다.",
      "만 14세 이상만 가입할 수 있다는 것을 더했습니다.",
      "같은 사진을 두 번 세지 않고 다시 읽을 때 같은 사진인지 확인하려고, 사진에서 계산한 값을 하루 동안 둔다는 것을 더했습니다.",
      "공개 노트의 과목을 받고, 공개 노트를 쓰는 사람 수를 세어 보여 준다는 것을 더했습니다.",
      "계정을 삭제해도 법에 따라 보관하는 거래 기록과 그 항목, 보관 기간, 근거 법을 더했습니다.",
      "플러스 환불 요청을 처리하기 위해 결제 이후의 서비스 이용 기록을 확인한다는 이용 목적을 더했습니다.",
      "Google Play에서 산 플러스의 환불을 처리할 때 주문 번호와 구매자 이메일을 확인할 수 있다는 것을 더했습니다.",
      "플러스 구매 기록에 주문 번호를 더했습니다.",
      "앱 스토어가 판매자로서 결제와 환불을 처리한다고 적었던 것을, 결제가 앱 스토어를 통해 처리된다고 바로잡았습니다.",
      "시험 모드를 켜면 시험 날짜와 고른 노트를 저장하고, 하루에 공부할 양을 계산하는 데 쓴다는 것을 더했습니다.",
      "하루 학습 시간을 고르면 그 시간을 저장하고, 오늘의 목표를 계산하는 데 쓴다는 것을 더했습니다.",
      "관리자 계정으로 한 일의 기록은 그 계정을 삭제해도 보관한다는 것을 더했습니다.",
      "AI 연결을 쓸 때 연결한 서비스가 받는 것을 더했습니다.",
      "글 전체의 말투를 격식 있는 말투로 바꿨습니다. 말투만 바꾼 곳은 뜻이 같습니다.",
    ],
    digest: "72418ca1d4f85bf06b02cba8d71747b5cbe1aa466645e475cf16b5791034ca9d",
  },
])("$name, from 2027-01-02", (document) => {
  const { page, published, latest, path, changes, earlier, added, digest } = document;

  it("says which text applies until then, and lists every change from it", async () => {
    await render(page, {});

    const section = screen.getByRole("region", { name: changes });
    expect(section).toHaveTextContent(
      `2027년 1월 1일까지는 ${earlier}부터 시행한 글이 적용됐습니다. 그 글에서 바뀐 점은 다음과 같습니다.`,
    );
    expect(
      within(section)
        .getAllByRole("listitem")
        .map((item) => item.textContent),
    ).toEqual(added);
    expect(
      within(section).getByRole("link", { name: "시행 전에 바뀌어 적용되지 않은 글 보기" }),
    ).toHaveAttribute("href", path);
  });

  it("keeps the replaced text word for word, under a notice that it never applied", async () => {
    await render(published, {});

    const notice =
      "이 글은 시행 전에 바뀌어 적용되지 않았습니다. 2027년 1월 2일부터는 최신 글이 적용됩니다.";
    expect(screen.getByRole("link", { name: "최신 글" })).toHaveAttribute("href", latest);
    const text = screen.getByRole("main").textContent.replace(/\s+/g, " ");
    expect(text.indexOf(notice)).toBeGreaterThan(-1);
    expect(text.indexOf(notice)).toBeLessThan(text.indexOf("알아몰라 운영자(이하"));
    expect(createHash("sha256").update(text.replace(notice, "")).digest("hex")).toBe(digest);
  });
});

describe.each([
  {
    name: "the privacy policy",
    current: PrivacyPage,
    published: PublishedPrivacyPage,
    past: DecemberPrivacyPage,
    path: "/privacy",
    date: "2026-12-22",
    words: "2026년 12월 22일부터 시행한 글",
    period: "이전 글입니다. 2026년 12월 22일부터 2027년 1월 1일까지 적용됩니다.",
    digest: "3fc553d35c3cdc2987f4d2451a7060db86f586dcfa4fb3f68eedf7bc7188e742",
  },
  {
    name: "the terms of service",
    current: TermsPage,
    published: PublishedTermsPage,
    past: NovemberTermsPage,
    path: "/terms",
    date: "2026-11-30",
    words: "2026년 11월 30일부터 시행한 글",
    period: "이전 글입니다. 2026년 11월 30일부터 2027년 1월 1일까지 적용됩니다.",
    digest: "40bb2756b9927c0cefdcda48a182f9eaac990dc8cbc8aa8300c748f3f9a01555",
  },
])("$name, on the text before 2027-01-02", (document) => {
  const { current, published, past, path: latest, date, words, period, digest } = document;

  it("is linked from the words that name it, on the latest text and on that of 2027-01-04", async () => {
    for (const page of [current, published]) {
      await render(page, {});

      for (const link of screen.getAllByRole("link", { name: words })) {
        expect(link).toHaveAttribute("href", `${latest}/${date}`);
      }
      expect(screen.getByRole("main").textContent.replace(/\s+/g, " ")).toMatch(
        new RegExp(`(전에는|전까지는|1일까지는) ${words}`),
      );
      cleanup();
    }
  });

  it("says first when it applied, links the latest text, and is kept word for word", async () => {
    await render(past, {});

    const main = screen.getByRole("main");
    expect(main).toHaveTextContent(period);
    expect(screen.getByRole("link", { name: "최신 글 보기" })).toHaveAttribute("href", latest);
    const text = main.textContent.replace(/\s+/g, " ");
    expect(createHash("sha256").update(text).digest("hex")).toBe(digest);
  });
});

describe("the legal documents, on the earlier texts they name", () => {
  it.each([
    { path: "privacy", pages: [PrivacyPage, PublishedPrivacyPage, DecemberPrivacyPage] },
    { path: "terms", pages: [TermsPage, PublishedTermsPage, NovemberTermsPage] },
  ])("keep a page at /$path/<date> for every past effective date", async ({ path: doc, pages }) => {
    const named = new Set<string>();
    for (const page of pages) {
      await render(page, {});
      const text = screen.getByRole("main").textContent;
      for (const [, year, month, day] of text.matchAll(
        /(\d{4})년 (\d{1,2})월 (\d{1,2})일부터 시행(?:한|하는) 글/g,
      )) {
        named.add(
          `${year ?? ""}-${(month ?? "").padStart(2, "0")}-${(day ?? "").padStart(2, "0")}`,
        );
      }
      cleanup();
    }

    // Control: the pattern finds the dates the documents name.
    expect(named.size).toBeGreaterThan(0);
    for (const date of named) {
      const page = path.join(import.meta.dirname, "..", "(legal)", doc, date, "page.tsx");
      expect(existsSync(page), `${doc}/${date}`).toBe(true);
    }
  });
});
