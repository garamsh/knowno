"use client";

import type { ReactNode } from "react";

/** A button named by its [children], in the look of [className], for picking a PDF. */
export function PdfSource({
  className,
  pick,
  children,
}: {
  className: string;
  pick: (file: File) => void;
  children: ReactNode;
}) {
  return (
    <label className={`${className} cursor-pointer`}>
      {children}
      <input
        type="file"
        accept="application/pdf,.pdf"
        onChange={(event) => {
          const file = event.currentTarget.files?.[0];
          event.currentTarget.value = "";
          if (file) pick(file);
        }}
        className="sr-only"
      />
    </label>
  );
}
