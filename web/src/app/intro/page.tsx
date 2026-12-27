import type { Metadata, Viewport } from "next";
import type { ReactNode } from "react";

import { LockupOnHero, Mascot } from "@/design/brand";
import { PageLoadLink } from "@/design/page-load-link";
import { LegalLinks, SellerInfo } from "@/features/legal";

import { listed } from "../site";
import { PhotoScene, RecallScene, ReviewDaysScene } from "./_components/scenes";

const title = "알아몰라 - 잊을 때쯤 다시 보여 주는 암기 서비스";
const description =
  "외우고 싶은 것을 카드로 만들면, 알아몰라가 복습할 때를 정해 다시 보여 드립니다. 무료로 시작할 수 있습니다.";

export const metadata: Metadata = {
  title,
  description,
  ...listed("/"),
  openGraph: {
    type: "website",
    locale: "ko_KR",
    siteName: "알아몰라",
    url: "/",
    title,
    description,
    images: [
      {
        url: "/share.png",
        width: 1200,
        height: 630,
        alt: "잊을 때쯤 다시 보여 드립니다. 외운 말들을 떠올리는 말랑이",
      },
    ],
  },
  twitter: { card: "summary_large_image" },
};

/** The page opens on the hero, so the browser's bar takes its colour in each theme. */
export const viewport: Viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#2547D0" },
    { media: "(prefers-color-scheme: dark)", color: "#1A2F78" },
  ],
};

const column = "mx-auto w-full max-w-390 px-gutter md:px-15";

/** What the service does, a row each, the picture on alternate sides the words and first where they stack. */
const features: readonly { heading: string; text: string; scene: ReactNode }[] = [
  {
    heading: "단어장을 찍으면 카드가 됩니다",
    text: "사진에서 단어와 뜻을 찾아 정리합니다. 확인하고 필요한 카드만 저장하세요.",
    scene: <PhotoScene />,
  },
  {
    heading: "복습할 날은 알아몰라가 정합니다",
    text: "헷갈리는 카드는 자주, 잘 아는 카드는 가끔 보여 드립니다.",
    scene: <ReviewDaysScene />,
  },
];

const prices = [
  ["카드 만들기와 복습", "무료"],
  ["사진으로 카드 만들기", "한 달 1장까지 무료"],
] as const;

/** The drawing's button, amber on the hero with no edge under it, where the shared one is white on an edge (ADR 0307). */
function StartLink({ className }: { className: string }) {
  return (
    <PageLoadLink
      href="/login"
      className={`pressable inline-block max-w-full rounded-chip bg-tint-amber px-8 py-4 text-center text-intro-action break-keep text-ink outline-offset-2 outline-on-hero focus-visible:outline-2 md:px-10 md:py-5 dark:bg-recall-fair dark:text-on-ink ${className}`}
    >
      무료로 시작하기
    </PageLoadLink>
  );
}

/** What knowno.app shows a visitor with no session, at `/` through the proxy (ADR 0307). */
export default function IntroPage() {
  return (
    <div className="bg-surface text-intro-body break-keep text-ink">
      <header className="absolute inset-x-0 top-0 z-10 text-on-hero">
        <div className={`${column} flex items-center justify-between gap-4 pt-5 md:pt-10`}>
          <LockupOnHero className="h-auto w-34 min-w-0 md:w-41" />
          <PageLoadLink
            href="/login"
            className="flex min-h-tap-target shrink-0 items-center text-body-strong font-extrabold md:text-whole-front outline-on-hero focus-visible:outline-2 focus-visible:outline-offset-2"
          >
            로그인
          </PageLoadLink>
        </div>
      </header>
      <main>
        <section className="relative flex min-h-211 flex-col overflow-hidden bg-hero text-on-hero md:min-h-[clamp(170*var(--spacing),56.25vw,270*var(--spacing))] md:justify-center">
          <div className={`${column} relative z-1 pt-28 pb-8 md:py-32`}>
            <div className="flex flex-col items-start md:max-w-[56%]">
              <h1 className="text-intro-title">
                잊을 때쯤
                <br />
                다시 보여 드립니다
              </h1>
              <p className="mt-4 max-w-lg text-balance md:mt-6 md:max-w-sm xl:max-w-lg">
                알아몰라는 외우고 싶은 것을 카드로 만들고, 알맞은 때에 복습하도록 돕는 암기
                서비스입니다.
              </p>
              <StartLink className="mt-7 md:mt-10" />
            </div>
          </div>
          <div className="mt-auto -mb-21 w-[112%] max-w-110 self-center md:absolute md:right-0 min-[106.25rem]:right-[calc(50%-212.5*var(--spacing))] md:-bottom-[9%] md:mb-0 md:w-[45%] xl:w-[49%] md:max-w-232">
            <RecallScene />
          </div>
        </section>

        <div className={`${column} py-12 md:py-32`}>
          {features.map(({ heading, text, scene }) => (
            <section
              key={heading}
              className="group flex flex-col gap-6 py-10 md:grid md:odd:grid-cols-[1.12fr_1fr] md:even:grid-cols-[1fr_1.12fr] md:items-center md:gap-[7%] md:py-17"
            >
              <div>
                <h2 className="text-intro-heading text-balance">{heading}</h2>
                <p className="mt-3 max-w-xl text-balance text-ink-2 md:mt-5">{text}</p>
              </div>
              <div className="order-first md:group-even:order-none">{scene}</div>
            </section>
          ))}
        </div>

        <section className="bg-ground py-18 md:py-32">
          <div
            className={`${column} flex flex-col gap-8 md:grid md:grid-cols-[1fr_1.12fr] md:gap-[7%]`}
          >
            <div>
              <h2 className="text-intro-heading text-balance">무료로 시작할 수 있습니다</h2>
              <p className="mt-3 text-balance text-ink-2 md:mt-5">
                쓰던 Anki, 엑셀, CSV 파일도 가져올 수 있습니다.
              </p>
            </div>
            <dl className="md:self-start border-t-3 border-ink">
              {prices.map(([what, price]) => (
                <div
                  key={what}
                  className="flex flex-wrap justify-between gap-x-6 border-b border-outline py-4 md:py-6"
                >
                  <dt>{what}</dt>
                  <dd className="font-extrabold">{price}</dd>
                </div>
              ))}
            </dl>
          </div>
        </section>

        <section className="flex flex-col items-center overflow-hidden bg-hero px-gutter pt-19 text-center text-on-hero md:pt-30">
          <h2 className="text-intro-heading text-balance">오늘 외울 것부터 시작해 보세요</h2>
          <StartLink className="mt-7 md:mt-10" />
          <div className="mt-10 aspect-[1024/640] w-65 max-w-full overflow-hidden md:mt-12 md:w-107">
            <Mascot expression="happy" className="h-auto w-full" />
          </div>
        </section>
      </main>
      <div className={`${column} flex flex-col items-start gap-2 pt-8 pb-10 md:pt-12 md:pb-14`}>
        <div className="-ml-2">
          <LegalLinks />
        </div>
        <SellerInfo />
      </div>
    </div>
  );
}
