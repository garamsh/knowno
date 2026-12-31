import type { Content } from "../card-content";
import { SideText } from "./side-text";
import { AppIcon } from "@/design/app-icon";

/**
 * One side of a split card in a note's card list (ADR 0370): its photos as thumbnails, then its
 * words, cut at eight lines, each sound an icon after them.
 */
export function ListedSide({ blocks }: { blocks: Content[] }) {
  const photos = blocks.filter((block) => block.kind === "image");
  const sounds = blocks.filter((block) => block.kind === "audio");
  const words = blocks.filter((block) => block.kind !== "image" && block.kind !== "audio");
  const text = (words.length > 0 || sounds.length > 0) && (
    <span className={`line-clamp-8 break-keep ${words.length === 1 ? "[&>span]:inline" : ""}`}>
      <SideText blocks={words} />
      {sounds.map((sound, index) => (
        <span key={index} data-sound={sound.media} className="ml-1 inline-block align-middle">
          <AppIcon name="sound" className="size-5" />
        </span>
      ))}
    </span>
  );
  if (photos.length === 0) return text;
  return (
    <span className="flex flex-wrap items-center gap-x-3 gap-y-2">
      {photos.map((photo) => (
        <span
          key={photo.media}
          data-image={photo.media}
          className="size-tap-target shrink-0 rounded-lg bg-ground bg-cover bg-center"
          style={photo.url ? { backgroundImage: `url("${photo.url}")` } : undefined}
        />
      ))}
      {text}
    </span>
  );
}
