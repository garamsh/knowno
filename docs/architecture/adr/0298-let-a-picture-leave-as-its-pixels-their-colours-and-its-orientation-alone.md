# ADR 0298: Let a picture leave as its pixels, their colours and its orientation alone

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A picture the app sends is drawn, or read by a model. Both need its pixels, the colour profile they are read by, and which way up it is.
- The app decodes a picked picture and encodes it as JPEG. The `image` package's encoder writes again the EXIF the decoder read.
- A copy of a public note stores the owner's file as it was read ([ADR 0113](0113-copy-a-public-deck-s-photos-and-sounds-into-the-copier-s-own-media-under-new-ids-when-the-deck-is-copied.md)), a JPEG, a PNG or a WebP.
- Without its profile, a Display P3 picture's pixels are read as sRGB: P3 (200, 60, 60) is sRGB (217, 42, 52), and would be drawn as (200, 60, 60), paler.
- Rejected:
  - Encoding a copied picture again. A JPEG loses quality at each copy, and a WebP photo grows several times over where it is encoded without loss.
  - Turning a copied picture upright, which needs it encoded again.
  - Naming the parts to leave out. A part no one listed would stay.

## Decision

- A picture the app sends or stores holds its pixels, their colours and its orientation, and nothing else.
- A picked picture is turned upright and encoded with its colour profile and no EXIF.
- A copied picture keeps its compressed pixels byte for byte. Of its file's parts, only those listed as holding pixels, colours or frames are copied. An orientation other than upright is written alone, as a new EXIF block. What follows the end of the image is left out.
- A copied picture whose parts cannot be told apart is left out of the copy, as a file that could not be read.

## Consequences

- A copied picture has the size and the pixels of its source, and a digest of its own.
- A part a format adds later is left out until it is listed.
- The parts are told apart by the app's own code, since no maintained Dart package does it for the three formats.

## Signs the decision was wrong

- A copied picture is drawn otherwise than its source.
- Copies lose pictures that the source note shows.
