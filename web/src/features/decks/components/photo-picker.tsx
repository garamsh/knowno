"use client";

import { ImagePlus } from "lucide-react";

import { buttonClass, type ButtonSize, type ButtonVariant } from "@/design/button";

/** A file picker drawn as a button: any image, which the browser then prepares as JPEG. */
export function PhotoPicker({
  label,
  camera,
  multiple,
  look,
  pick,
  icon = false,
  disabled = false,
}: {
  label: string;
  camera: boolean;
  multiple: boolean;
  look: [ButtonVariant, ButtonSize];
  pick: (files: File[]) => void;
  icon?: boolean;
  disabled?: boolean;
}) {
  return (
    <label className={`${buttonClass(...look)} w-full`}>
      {icon && <ImagePlus aria-hidden className="size-small-icon" />}
      {label}
      <input
        type="file"
        accept="image/*"
        capture={camera ? "environment" : undefined}
        multiple={multiple}
        disabled={disabled}
        onChange={(event) => {
          const chosen = Array.from(event.currentTarget.files ?? []);
          event.currentTarget.value = "";
          // A cancelled picker opens nothing and shows no error.
          if (chosen.length) pick(chosen);
        }}
        className="sr-only"
      />
    </label>
  );
}
