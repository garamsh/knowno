import type { RefObject } from "react";

import { EmptyState } from "@/design/empty-state";

/**
 * What stands in place of the [things] of a list whose [search] keeps none: [clear] empties the
 * search, whose [field] then has the focus the pressed button held.
 */
export function NoMatches({
  things,
  search,
  field,
  clear,
}: {
  things: "노트" | "카드";
  search: string;
  field: RefObject<HTMLInputElement | null>;
  clear: () => void;
}) {
  return (
    <EmptyState
      title={`‘${search.trim()}’ ${things}가 없어요`}
      line="다른 낱말로 찾아 보세요"
      action={{
        label: "검색 지우기",
        press: () => {
          clear();
          field.current?.focus();
        },
      }}
    />
  );
}
