"use client";

import type { ReactNode } from "react";

import { AppIcon } from "@/design/app-icon";
import { Sheet } from "@/design/sheet";
import { useWide } from "@/design/use-wide";

type Pick = (files: File[], camera: boolean) => void;

/** The browser's picker of images; one that is cancelled picks nothing. */
function PhotoInput({
  label,
  camera = false,
  multiple,
  pick,
}: {
  label: string;
  camera?: boolean;
  multiple: boolean;
  pick: Pick;
}) {
  return (
    <input
      type="file"
      aria-label={label}
      accept="image/*"
      capture={camera ? "environment" : undefined}
      multiple={multiple && !camera}
      onChange={(event) => {
        const files = Array.from(event.currentTarget.files ?? []);
        event.currentTarget.value = "";
        if (files.length) pick(files, camera);
      }}
      className="sr-only"
    />
  );
}

/**
 * A button named [label] for adding photos, [children] in the look of [className]: from 1024 px the
 * browser's file picker, below it [ask], which shows a [PhotoSourceSheet].
 */
export function PhotoSourceButton({
  label,
  multiple,
  className,
  ask,
  pick,
  children,
}: {
  label: string;
  multiple: boolean;
  className: string;
  ask: () => void;
  pick: Pick;
  children: ReactNode;
}) {
  const wide = useWide();
  return wide ? (
    <label
      className={`${className} cursor-pointer focus-within:outline-2 focus-within:outline-offset-2 focus-within:outline-ink`}
    >
      {children}
      <PhotoInput label={label} multiple={multiple} pick={pick} />
    </label>
  ) : (
    <button
      type="button"
      aria-label={label}
      aria-haspopup="dialog"
      onClick={ask}
      className={className}
    >
      {children}
    </button>
  );
}

/** Where photos come from: "사진 찍기", one at a time, or "앨범에서 고르기". */
export function PhotoSourceSheet({
  title,
  multiple,
  pick,
  close,
}: {
  title: string;
  multiple: boolean;
  pick: Pick;
  close: () => void;
}) {
  return (
    <Sheet title={title} close={close}>
      <div className="mb-2 divide-y divide-hairline overflow-hidden rounded-group bg-surface">
        {[
          { label: "사진 찍기", camera: true, icon: "camera" as const },
          { label: "앨범에서 고르기", camera: false, icon: "photo" as const },
        ].map(({ label, camera, icon }) => (
          <label
            key={label}
            className="pressable flex min-h-cta w-full cursor-pointer items-center gap-4 px-4 text-left text-body-strong focus-within:outline-2 focus-within:-outline-offset-2 focus-within:outline-ink"
          >
            <AppIcon name={icon} className="size-6 text-ink-2" oneColour />
            {label}
            <PhotoInput label={label} camera={camera} multiple={multiple} pick={pick} />
          </label>
        ))}
      </div>
    </Sheet>
  );
}
