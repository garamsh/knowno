import { NoteCover, ReadFailure } from "@/features/decks";
import { AnalysisView, readAnalysis, studyHref } from "@/features/study";

/** The 분석 page's content, read on the server and folded through the engine there (ADR 0047). */
export async function RecordContent() {
  const read = await readAnalysis();
  if ("failure" in read) return <ReadFailure failure={read.failure} />;
  const { analysis, notes } = read.read;
  const stuck = analysis.stuck.find(({ deckId }) => notes.has(deckId));
  const stuckHref = stuck ? studyHref([stuck.deckId]) : null;
  const covers = new Map(
    analysis.stuck.flatMap(({ deckId }) => {
      const note = notes.get(deckId);
      if (!note) return [];
      return [
        [
          deckId,
          <NoteCover
            key={deckId}
            deck={note.deck}
            painted={note.progress.painted}
            size="size-11"
          />,
        ],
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
