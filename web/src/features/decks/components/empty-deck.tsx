import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { arriveWith } from "@/design/use-address";

/**
 * A deck's page while the deck holds no card: the sleepy mascot at `mascot-medium` over the phone's
 * one sentence as a heading, and "카드 추가" under it, the page's primary. It opens the sheet of the
 * header's "+ 카드 추가", which stays on the page once the first card is saved, as this does not.
 */
export function EmptyDeck() {
  return (
    <section
      aria-labelledby="empty-deck-title"
      className="flex flex-col items-center gap-4 pt-10 text-center"
    >
      <Mascot expression="sleepy" className="size-mascot-medium" />
      <h2 id="empty-deck-title" className="text-body-strong break-keep">
        아직 카드가 없어요
      </h2>
      <button
        type="button"
        onClick={() => {
          arriveWith("adding", "1");
        }}
        className={`${buttonClass("primary", "cta")} w-full`}
      >
        카드 추가
      </button>
    </section>
  );
}
