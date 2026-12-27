# ADR 0334: Leave an empty blank out of the preview, and refuse it at save

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0101](0101-edit-a-cloze-as-one-face-with-its-blanks-as-blocks-in-the-line-and-a-single-insert-blank-action.md) drew an empty blank in the preview as an empty block. A 빈칸 문장 has since become a text in Anki's syntax, in which the engine reads a cloze with no answer as plain text, so the preview showed `{{c3::}}` itself.
- A save counted only the clozes with an answer. With one filled, a text holding an empty one was saved, and study then showed its braces.
- Rejected: dropping the empty blank at save without a word. The user opened it to put something in it.

## Decision

- The preview, and the line drawn under the field on both clients, leave out a blank that holds no text.
- A save with an empty blank is refused under the line with "빈칸에 내용을 넣어 주세요", on both clients. A line with no blank at all keeps "빈칸을 하나 이상 넣어 주세요".
- What counts as a blank stays the engine's reading: braces in code are text.

This supersedes ADR 0101's "an empty one as an empty block."

## Consequences

- A card stored earlier with an empty blank is asked to fill or remove it at its next edit.

## Signs the decision was wrong

- Users report a blank they opened missing from the preview.
