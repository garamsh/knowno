import { BrandMark } from "@/design/brand";

/** The admin host's brand: the mark, the left end of the lockup, beside 알아몰라 and "관리자". */
export function AdminBrand() {
  return (
    <span className="flex items-center gap-2.25 text-headline">
      <span aria-hidden className="block size-6 overflow-hidden">
        <BrandMark mark="lockup" className="h-6 w-auto max-w-none" />
      </span>
      알아몰라
      <span className="rounded-sm border border-outline px-1.25 text-micro font-medium text-muted">
        관리자
      </span>
    </span>
  );
}
