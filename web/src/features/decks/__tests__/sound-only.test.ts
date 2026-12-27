import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import { soundOnly } from "../sound-only";

// The sounds of supabase/fixtures/sound/, which app/test/media/sound_only_test.dart reads too, so
// the phone and the web store the same bytes.

const root = path.join(import.meta.dirname, "../../../../..");
const fixture = (name: string) =>
  new Uint8Array(readFileSync(path.join(root, "supabase/fixtures/sound", name)));
const { stored: digests } = JSON.parse(new TextDecoder().decode(fixture("sounds.json"))) as {
  stored: Record<string, string>;
};
const text = (bytes: Uint8Array) => Buffer.from(bytes).toString("latin1");
const stored = (bytes: Uint8Array): Uint8Array => {
  const sound = soundOnly(bytes);
  if (!sound) throw new Error("the file is unreadable");
  return sound;
};

describe("a sound file, as the phone's soundOnly", () => {
  it.each(Object.entries(digests))("keeps the sound of %s and loses the rest", (name, digest) => {
    const file = fixture(name);
    expect(text(file)).toContain("Halcyon");

    const sound = stored(file);

    expect(text(sound)).not.toContain("Halcyon");
    expect(createHash("sha256").update(sound).digest("hex")).toBe(digest);
    expect(stored(sound)).toEqual(sound);
  });

  it("refuses an MPEG-4 file cut short anywhere, where it takes the whole", () => {
    for (const name of ["moov-first.m4a", "moov-last.m4a"]) {
      const file = fixture(name);
      expect(stored(file)).toHaveLength(file.length);
      const taken = Array.from(file.keys()).filter((length) => soundOnly(file.subarray(0, length)));
      expect(taken, name).toEqual([]);
    }
  });

  it("refuses an MPEG-4 file whose sound is not where it says", () => {
    const file = fixture("moov-last.m4a");
    new DataView(file.buffer).setUint32(text(file).indexOf("stco") + 12, file.length);

    expect(soundOnly(file)).toBeNull();
  });

  it("refuses an MPEG-4 file whose sound is encrypted", () => {
    const file = fixture("entry.m4a");
    file.set(Buffer.from("sinf"), text(file).indexOf("pinf"));

    expect(soundOnly(file)).toBeNull();
  });

  it("loses an MP3 file's last frame cut short and keeps the others", () => {
    const sound = stored(fixture("tagged.mp3"));

    const cut = stored(sound.subarray(0, sound.length - 1));

    expect(cut.length).toBeGreaterThan(0);
    expect(cut.length).toBeLessThan(sound.length - 1);
    expect(cut).toEqual(sound.slice(0, cut.length));
  });

  it("refuses a file without a sound", () => {
    expect(soundOnly(new Uint8Array(0))).toBeNull();
    expect(soundOnly(new Uint8Array(4096))).toBeNull();
  });
});
