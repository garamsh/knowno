import Link from "next/link";

import type { UserDeck } from "../read-admin";
import { Tag } from "./admin-ui";
import { DeckStateChips } from "./deck-state";

/** Every live note of a user, public or private, with its reports, each opening the note read-only. */
export function UserDecks({ decks }: { decks: UserDeck[] }) {
  if (decks.length === 0) {
    return (
      <p className="px-5 pb-3.5 text-muted">
        노트가 없어요. 이 사용자가 노트를 만들면 여기에 보여요.
      </p>
    );
  }
  return (
    <ul className="divide-y divide-hairline">
      {decks.map((deck) => (
        <li key={deck.id}>
          <Link
            href={`/decks/${deck.id}`}
            className="pressable flex min-h-10 items-center gap-2.5 px-5 py-1.5 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink"
          >
            <span className="min-w-0 flex-1 truncate">{deck.name}</span>
            <span className="shrink-0 text-caption text-muted">카드 {deck.cards}장</span>
            <DeckStateChips
              state={{ visibility: deck.visibility, hidden: deck.hidden, deleted: false }}
            />
            {deck.reports > 0 && <Tag tone="warn">신고 {deck.reports}</Tag>}
            {deck.removed && <Tag tone="warn">공유 삭제</Tag>}
          </Link>
        </li>
      ))}
    </ul>
  );
}
