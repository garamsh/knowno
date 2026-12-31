import { settingsGroupClass } from "@/design/settings-list";
import { Skeleton, SkeletonLine } from "@/design/skeleton";

/**
 * A settings page while the session is read: groups of [rows] rows, in their sizes, the first
 * row as high as the account's card on 설정's first page, [account].
 */
export function ProfileSkeleton({
  rows = [1, 2, 3],
  account = false,
}: {
  rows?: number[];
  account?: boolean;
}) {
  return (
    <Skeleton status="설정을 불러오는 중이에요." className="flex flex-col gap-5">
      {rows.map((count, group) => (
        <div key={group} className={settingsGroupClass}>
          {Array.from({ length: count }, (_, row) => (
            <span
              key={row}
              className={`flex items-center px-4 py-3 ${account && group === 0 ? "min-h-settings-account" : "min-h-settings-row"}`}
            >
              <SkeletonLine text="text-settings-row" width="w-1/3" />
            </span>
          ))}
        </div>
      ))}
    </Skeleton>
  );
}
