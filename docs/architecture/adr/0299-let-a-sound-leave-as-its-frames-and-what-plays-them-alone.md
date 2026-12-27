# ADR 0299: Let a sound leave as its frames and what plays them alone

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0298](0298-let-a-picture-leave-as-its-pixels-their-colours-and-its-orientation-alone.md) lets a picture leave as its pixels, their colours and its orientation. A sound is played, which needs its compressed frames and the tables that find and time them.
- [ADR 0112](0112-store-an-audio-block-by-media-id-and-length-up-to-60-seconds-and-play-the-front-s-sound-once-as-a-study-card-appears.md) stores a picked `.m4a` or `.mp3` as it is, tags, cover and chapter names included.
- An MPEG-4 file's tables name its frames by their place in the file. A part taken out moves them, and every table must then be rewritten.
- The names of an MPEG-4 file's chapters are a track of their own, whose text lies among the frames.
- Rejected:
  - Taking the parts out and rewriting the tables. One place left wrong makes the file silent.
  - Encoding the sound again, which loses quality.
  - FFmpeg on the phone and in the browser. It adds a native library or a WebAssembly build of several megabytes for this alone.
  - Naming the parts to leave out. A part no one listed would stay.

## Decision

- A picked or copied sound is stored as its frames and what plays them, on the phone and on the web. The frames are not encoded again.
- An MPEG-4 file keeps its length. Of its boxes, only those listed as finding, timing or decoding a sound are kept. Every other box becomes an empty `free` box where it stands, every byte of `mdat` that no sound track names becomes 0, and so do the times and names in the boxes that stay. This holds for a fragmented file too.
- The boxes inside a sample description follow the same rule: only those listed as decoding a sound are kept. A description that says its sound is encrypted is refused.
- Of an MP3 or an ADTS AAC file, only the frames are kept.
- A file cut short, or whose sound cannot be told apart, is refused as one no player reads, with the same words. A copy leaves it out. Of an MP3 or ADTS AAC file only a last frame cut short is left out, a fraction of a second: such files are common, and play.
- A recording made in the app or on the web is stored as the recorder wrote it.
- This supersedes ADR 0112's "stored as it is" for a picked file; the rest of it stands.

## Consequences

- A stored MPEG-4 sound is as large as the file picked, its cover's bytes being 0.
- The silence at a sound's ends that iTunes writes in a tag, and not in an edit list, is played.
- The app and the web each hold the rule in code of their own, kept to one result by `supabase/fixtures/sound/`.

## Signs the decision was wrong

- Files that other players play are refused.
- A sound plays otherwise after it is stored.
