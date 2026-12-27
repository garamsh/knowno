"use client";

import { Sheet } from "@/design/sheet";

import type { PreviousAnswer } from "../session";
import { previousStepsOf } from "./card-scroll";
import { CardSide } from "./card-side";
import { GradeChip, grades } from "./graded-card";
import { SoundControls } from "./sound-controls";

/**
 * The whole of a card answered earlier, front and back, or a whole card's front with its blanks
 * filled, each with its sounds' controls (ADR 0112), under its answer's chip, in the sizes of the
 * previous card it opens from and all start-aligned (ADR 0339), in the sheet until it is closed by "닫기", Esc or a click outside it.
 */
export function CardDetail({
  answer,
  onClose,
}: {
  answer: Pick<PreviousAnswer, "card" | "answer">;
  onClose: () => void;
}) {
  const sounds = answer.card.sounds;

  return (
    <Sheet title="카드" close={onClose}>
      <div className="flex flex-col gap-4 pb-2">
        <p>
          <GradeChip answer={answer.answer} />
          <span className="sr-only">응답: {grades[answer.answer].name}</span>
        </p>
        {answer.card.whole ? (
          <>
            <div className="text-back">{answer.card.whole.filled}</div>
            {sounds && <SoundControls sounds={[...sounds.front, ...sounds.back]} />}
          </>
        ) : (
          <>
            <section aria-labelledby="card-detail-front" className="flex flex-col gap-2">
              <h3 id="card-detail-front" className="text-section text-muted">
                앞면
              </h3>
              <div className={`${previousStepsOf(answer.card.frontLength)[0]} wrap-break-word`}>
                {answer.card.sides?.front ?? <CardSide blocks={answer.card.front} />}
              </div>
              {sounds && <SoundControls sounds={sounds.front} />}
            </section>
            <section aria-labelledby="card-detail-back" className="flex flex-col gap-2">
              <h3 id="card-detail-back" className="text-section text-muted">
                뒷면
              </h3>
              <div className="text-previous-back wrap-break-word">
                {answer.card.sides?.back ?? <CardSide blocks={answer.card.back} />}
              </div>
              {sounds && <SoundControls sounds={sounds.back} />}
            </section>
          </>
        )}
      </div>
    </Sheet>
  );
}
