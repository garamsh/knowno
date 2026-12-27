import { coverOf, CoverTile, ReadFailure } from "@/features/decks";
import {
  AnalysisView,
  countDay,
  dayPlanOf,
  readAnalysis,
  readToday,
  studyHref,
} from "@/features/study";

/** The 분석 page's content, read on the server and folded through the engine there (ADR 0047). */
export async function RecordContent() {
  const read = await readAnalysis();
  if ("failure" in read) return <ReadFailure failure={read.failure} />;
  const { analysis, notes } = read.read;
  const stuck = analysis.stuck.find(({ deckId }) => notes.has(deckId));
  let stuckHref: string | null = null;
  if (stuck) {
    const studyDay = await readToday();
    if ("failure" in studyDay) return <ReadFailure failure={studyDay.failure} />;
    const { states, day, answers } = studyDay.today;
    const cards = read.cards.filter((card) => card.deckId === stuck.deckId);
    const left = countDay(dayPlanOf(cards, states, day, answers), states);
    stuckHref =
      left.review + left.fresh > 0
        ? studyHref([stuck.deckId])
        : `/decks/${encodeURIComponent(stuck.deckId)}`;
  }
  const covers = new Map(
    analysis.stuck.flatMap(({ deckId }) => {
      const note = notes.get(deckId);
      if (!note) return [];
      const { id, name, icon } = note.deck;
      const cover = coverOf({ id, name, icon });
      return [
        [deckId, <CoverTile key={id} cover={cover} painted={note.progress.painted} size="size-11" />],
      ];
    }),
  );
  return (
    <AnalysisView
      covers={covers}
      {...read.read}
      stuckHref={stuckHref}
      studyHref={studyHref([...notes.keys()])}
    />
  );
}
