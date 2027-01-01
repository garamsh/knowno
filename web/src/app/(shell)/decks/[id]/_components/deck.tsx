import { notFound } from "next/navigation";

import { ScreenSkeleton } from "@/design/screen-skeleton";
import {
  AuthoringButton,
  CardGrid,
  type LibraryFailure,
  NoteSettings,
  parseDeckId,
  ReadFailure,
  readDisplayName,
  readRefusal,
} from "@/features/decks";
import {
  deckProgress,
  dueCount,
  ExamOnArrival,
  readToday,
  readyServerEngine,
  studyHref,
} from "@/features/study";

import { EnterLink } from "../../../_components/enter-link";
import { readExamSetup } from "../../../_components/read-exam-setup";
import { readDeck } from "./read-deck";

/**
 * The note [params] names, read on the server, as the final screens draw it (ADR 0150): its name
 * with "+ 카드 추가" and 노트 설정, then the
 * card search, "이 노트 학습" while it holds a card, and its cards. A note that does not
 * exist, or an id that names none, is not found.
 */
export async function Deck({ params }: { params: Promise<{ id: string }> }) {
  const deckId = parseDeckId((await params).id);
  if (!deckId) notFound();
  const [read, studyDay, displayName] = await Promise.all([
    readDeck(deckId),
    readToday(),
    readDisplayName(),
  ]);
  if ("failure" in read) return <Failure failure={read.failure} />;
  if ("failure" in studyDay) return <Failure failure={studyDay.failure} />;

  const deck = read.library.decks.find((candidate) => candidate.id === deckId);
  if (!deck) notFound();
  const { cards } = read.library;
  // Why a refused note was refused is read here, with the note, for its publish sheet.
  const refusal = deck.publication === "refused" ? await readRefusal(deck.id) : null;
  const { states, day, answers } = studyDay.today;
  const engine = await readyServerEngine();
  if ("failure" in engine) return <Failure failure={engine.failure} />;
  const due = dueCount(
    cards.map((card) => card.id),
    states,
    answers,
    day,
  );
  const { mastered, learning } = deckProgress(cards, states);
  const exam = await readExamSetup(studyDay.today);
  return (
    <>
      <CardGrid
        deck={deck}
        cards={cards}
        mastered={mastered}
        learning={learning}
        due={due}
        add={<AuthoringButton deck={deck} />}
        settings={
          <NoteSettings
            deck={deck}
            cardCount={cards.length}
            cards={cards}
            displayName={displayName}
            examOffered={exam !== null}
            {...(refusal !== null && { refusal })}
          />
        }
        study={<EnterLink href={studyHref([deck.id], "deck")} label="이 노트 학습" />}
      />
      {exam && <ExamOnArrival setup={exam} deckId={deck.id} />}
    </>
  );
}

/** A failed read under a heading saying the note could not be read. */
function Failure({ failure }: { failure: LibraryFailure }) {
  return (
    <ScreenSkeleton title="노트를 불러오지 못했어요">
      <ReadFailure failure={failure} />
    </ScreenSkeleton>
  );
}
