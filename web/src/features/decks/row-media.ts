import { field } from "@/supabase/row";

import { parseCardContent } from "./card-content";
import { type MediaId, parseMediaId } from "./media";

/**
 * The photos and sounds the stored card [row] names, from its `front`, `back`, `template` and
 * `template_version`; none for a card this build cannot read, as on the phone.
 */
export function mediaOfRow(row: unknown): MediaId[] {
  const content = parseCardContent({
    front: field(row, "front"),
    back: field(row, "back"),
    template: field(row, "template"),
    templateVersion: field(row, "template_version"),
  });
  return (content ? [...content.front, ...content.back] : []).flatMap((block) =>
    block.kind === "image" || block.kind === "audio" ? (parseMediaId(block.media) ?? []) : [],
  );
}
