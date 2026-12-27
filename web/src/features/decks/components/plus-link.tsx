import Link from "next/link";

/** "플러스 알아보기", which opens 내 플랜. */
export function PlusLink() {
  return (
    <Link
      href="/account"
      className="pressable flex min-h-tap-target w-fit items-center rounded-field font-semibold text-accent outline-ink focus-visible:outline-2"
    >
      플러스 알아보기
    </Link>
  );
}
