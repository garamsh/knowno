import {
  audioLength,
  audioOf,
  type Card,
  type Content,
  describeContent,
  faceLength,
  holdsBlank,
  SideText,
  spokenCells,
  WholeCells,
} from "@/features/decks";

/**
 * [cards] as the study screen, a client module, which cannot import `decks`' entry point, takes
 * them: each side's text and length, a whole card's faces, the sides `decks` draws and the sounds.
 */
export function studyCards(cards: readonly Card[]) {
  // Each sound plays from the address the read signed (ADR 0112, ADR 0163).
  const sounds = (blocks: Content[]) =>
    audioOf(blocks).map((sound) => ({
      media: sound.media,
      length: audioLength(sound.durationMs),
      url: sound.url ?? null,
    }));
  return cards.map(({ cells, ...card }) => ({
    ...card,
    frontLength: faceLength(card.front),
    text: {
      front: describeContent(card.front),
      back: holdsBlank(cells) ? spokenCells(cells, true) : describeContent(card.back),
    },
    ...(holdsBlank(cells) && {
      whole: {
        spokenFront: spokenCells(cells, false),
        empty: <WholeCells cells={cells} revealed={false} studied />,
        filled: <WholeCells cells={cells} revealed studied />,
      },
    }),
    // A senses block's labels and a photo with no box are drawn as decks draws a side.
    ...([...card.front, ...card.back].some(
      (block) => block.kind === "senses" || block.kind === "image",
    ) && {
      sides: {
        front: <SideText blocks={card.front} photos />,
        back: <SideText blocks={card.back} photos />,
      },
    }),
    ...(audioOf([...card.front, ...card.back]).length > 0 && {
      sounds: { front: sounds(card.front), back: sounds(card.back) },
    }),
  }));
}
