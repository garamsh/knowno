# ADR 0345: Draw a PDF's pages with the system's own renderer and read the chosen ones as photos

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Study material often comes as a PDF. The function reads one picture a request, and a plan counts pictures.
- A PDF may have hundreds of pages, of which a user studies a few. Which ones, only the user knows.
- Android's `PdfRenderer` and iOS's PDFKit draw a page, and both tell a file with a password from a broken one.
- Rejected:
  - Sending the file for the server to read. The whole file would leave the device for a few of its pages, and the function would need a second kind of input with limits of its own.
  - `pdfx`. It gives one failure for a password and for a broken file, which the user is told apart, and writes each page drawn to a file and the opened file's path to the log on Android.
  - `pdfrx`. It carries a renderer of its own, which makes the app larger for what both systems hold already.
  - Asking for the password in the app. The system renderer takes one only on newer Android versions.

## Decision

- The user picks a PDF and chooses its pages on a screen of their pictures. The pages chosen are turned into pictures on the device and go on as photos do: one page is one photo, in the request, in the count and on the device.
- The file is never sent. Its pages are drawn over one channel, `app.knowno/pdf`, by about a hundred lines on each system, `PdfDrawing`, which open a file, draw one page at a time and close it. A failure is a code and names no file.
- The size is checked before the file is opened, and only the pages in sight are drawn to choose from.
- How many pages, how large a file and whether a PDF is taken at all are the server's values, in `extraction_allowance()`. Where one is missing, a PDF is not offered.
- A page is called by its own number in the file, wherever a photo is called by its place.
- The file stays open while the import's screen is, so that other pages can be chosen after those read. The job keeps the pictures alone, so once the screen is left the file is picked again.
- A device that cannot draw a PDF says that the file cannot be opened.

## Consequences

- The app holds code of its own for each system, which no test on a computer runs. The Dart side of the channel is tested over a substitute, and the drawing on a device.
- A PDF with a password has to be saved without it in another app first.
- Two systems draw the same page slightly differently.

## Signs the decision was wrong

- Pages that open elsewhere are often refused here.
- Users pick the same file again and again for its next pages.
