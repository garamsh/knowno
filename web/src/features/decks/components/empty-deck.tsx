import { EmptyState } from "@/design/empty-state";
import { arriveAt } from "@/design/use-address";

/**
 * A deck's page while the deck holds no card, in the phone's words. "카드 추가" opens the sheet of
 * the header's "+ 카드 추가", which stays on the page once the first card is saved, as this does not.
 */
export function EmptyDeck() {
  return (
    <EmptyState
      first
      title="아직 카드가 없어요"
      action={{
        label: "카드 추가",
        press: () => {
          arriveAt("adding");
        },
      }}
    />
  );
}
