import { Skeleton, SkeletonLine } from "@/design/skeleton";

/** The 분석 page while it is read: the suggestion over two columns of panels. */
export function RecordSkeleton() {
  return (
    <Skeleton status="분석을 불러오는 중이에요." className="flex flex-col gap-3.5">
      <span className="min-h-24 w-full rounded-panel bg-hairline" />
      <div className="grid gap-3.5 lg:grid-cols-2">
        {["h-44", "h-44", "h-56", "h-56"].map((size, index) => (
          <div key={index} className={`flex flex-col gap-3 rounded-panel bg-surface p-5 ${size}`}>
            <SkeletonLine text="text-body-strong" width="w-2/5" />
          </div>
        ))}
      </div>
    </Skeleton>
  );
}
