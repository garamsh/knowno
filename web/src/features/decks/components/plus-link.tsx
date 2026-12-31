"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import type { ReactNode } from "react";

import { leaveThen } from "@/design/use-back-entry";

/**
 * "플러스 알아보기", which opens 내 플랜 from a screen of the photo import. The import stands over every
 * page, so it is [close]d first.
 */
export function PlusLink({
  close,
  className = "pressable flex min-h-tap-target w-fit items-center rounded-field font-semibold text-accent outline-ink focus-visible:outline-2",
}: {
  close: () => void;
  className?: string;
}): ReactNode {
  const router = useRouter();
  return (
    <Link
      href="/account/plan"
      onClick={(event) => {
        // Opened in a tab of its own, it leaves this one as it is.
        if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
        event.preventDefault();
        leaveThen(() => {
          close();
          router.push("/account/plan");
        });
      }}
      className={className}
    >
      플러스 알아보기
    </Link>
  );
}
