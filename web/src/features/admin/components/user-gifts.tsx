import { formatDate } from "../format";
import { giftLabel, lastDayOf } from "../gift-terms";
import type { UserGift } from "../read-gifts";
import { revokeGift } from "../revoke-gift";
import { Empty } from "./admin-section";
import { SheetConfirm } from "./sheet-confirm";

/** When a gift runs, or how it ended. */
function span(gift: UserGift, now: number): string {
  if (gift.revokedAt !== null) return "거둠";
  if (gift.endsAt <= now) return "끝남";
  const until = `${lastDayOf(gift.endsAt)}까지`;
  if (gift.startsAt <= now) return until;
  // A Plus gift that follows another starts where that one ends.
  return `${lastDayOf(gift.startsAt + 86_400_000)}부터 ${until}`;
}

/** What an admin gave the user, newest first, with 거두기 on each that still runs. */
export function UserGifts({
  gifts,
  email,
  timeZone,
  now,
}: {
  gifts: readonly UserGift[];
  email: string;
  timeZone: string;
  now: number;
}) {
  if (gifts.length === 0) return <Empty>지급한 것이 없어요.</Empty>;
  return (
    <ul className="flex flex-col divide-y divide-hairline">
      {gifts.map((gift) => {
        const running = gift.revokedAt === null && gift.endsAt > now;
        const what = giftLabel(gift.kind, gift.amount);
        return (
          <li key={gift.id} className="flex items-start gap-3 px-5 py-2.5">
            <div className="min-w-0 flex-1">
              <p className={running ? "" : "text-muted"}>
                {what} · {span(gift, now)}
              </p>
              <p className="text-caption break-words text-muted">
                {[
                  formatDate(gift.createdAt, timeZone),
                  ...(gift.used === null ? [] : [`${gift.used.toLocaleString("ko-KR")}장 씀`]),
                  gift.reason,
                  ...(gift.givenByEmail === null ? [] : [gift.givenByEmail]),
                ].join(" · ")}
              </p>
            </div>
            {running && (
              <SheetConfirm
                look="destructive"
                label="거두기"
                question={`${email}에게 준 ${what}을 거둘까요?`}
                consequence={
                  gift.kind === "plus"
                    ? "남은 날이 바로 끝나요."
                    : "아직 안 쓴 사진이 사라져요. 쓴 것은 그대로예요."
                }
                confirmLabel="거두기"
                action={revokeGift.bind(null, gift.id)}
              />
            )}
          </li>
        );
      })}
    </ul>
  );
}
