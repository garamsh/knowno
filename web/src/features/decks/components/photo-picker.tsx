"use client";

import { AppIcon } from "@/design/app-icon";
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
      {icon && <AppIcon name="photo-add" className="size-small-icon" oneColour={disabled} />}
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
