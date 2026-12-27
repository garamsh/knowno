# ADR 0324: Open a PDF in the browser with PDF.js, and make cards of the pages picked, each as a photo

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Learners have much of what they study as PDFs. The extraction function reads one photo, and its allowance counts photos.
- A PDF can hold hundreds of pages, text without the fonts it names, scans in formats browsers do not decode (JPEG 2000, JBIG2), and a password.
- `pdfjs-dist` 6.5.438 is Mozilla's PDF.js, under Apache-2.0, with no known advisory in OSV on 2026-12-27. Its current build uses browser features of the last year; its `legacy` build carries them itself. It reads its tables of East Asian text, standard fonts and decoders by address, one file at a time as a page needs them, about 4 MB in all.
- Rejected:
  - Sending the PDF to a server that draws it. The file would leave the device whole, and the service would hold a second kind of upload.
  - Taking only the text out of it. Tables, figures and the order of columns are lost, and a scan holds no text.
  - The library's files from a public CDN. The page would tell another party that a user opened a PDF.
  - Copies of those files in the repository. They would part from the installed version.
  - Drawing every page as the file opens. A long file would hold the browser's memory and time for pages nobody picks.

## Decision

- A PDF is opened and drawn in the browser alone. Nothing of it is sent but the pages picked, each as the JPEG a photo is sent as, and read and counted as one photo.
- Whether PDFs are taken, how large a file may be and how many pages can be picked at once are the service's to say. Where it does not say, the web offers none.
- The file's size is looked at before it is read. A locked file, a damaged one and a reader that could not be loaded are told apart.
- Pages are drawn one at a time: small, as they come near the screen, and at the size of a photo once cards are asked for.
- PDF.js, in its `legacy` build, is loaded as the first PDF is opened. The files it reads by address are copied from the installed package into `public/pdfjs/<version>/`, which the repository ignores, as `next.config.ts` is read for a build or `next dev`.

## Consequences

- The image of the web grows by about 5 MB. A user who opens no PDF loads none of it.
- Text whose font the file does not hold is drawn in a font of the device, and can look unlike the original.
- The pages picked are all drawn before the first is sent, and the button counts them. Where some cannot be drawn, none is sent, and they are named together.
- A tab opened before a deployment that moved PDF.js finds none of its version's files, and says so of the file until it is loaded again.

## Signs the decision was wrong

- Files that open elsewhere are told damaged here.
- Browsers run out of memory on files within the service's size.
