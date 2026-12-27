# ADR 0352: Draw the email button with Google's own stroke, so the two white sign-in buttons match

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A review of every screen on 2026-12-27 found that Google's button and the email button read as two kinds of button: Google's stroke is dark, `#747775` in the light theme, and the email button's, the `outline` token ([ADR 0264](0264-show-apple-s-ios-system-sign-in-button-in-the-app-and-space-the-three-sign-in-buttons-12-apart.md), [ADR 0265](0265-draw-the-web-s-three-sign-in-buttons-as-one-48-high-group-with-continue-copy-and-a-login-only-email-button.md)), is faint beside it.
- Google's branding guidelines set its button's stroke, so the one free to change is the email button's.
- The two already share the height, 48, and the radius, 24.
- Rejected: 56 high for the group, as the review proposed. Apple's title is 43% of its button's height, and [ADR 0194](0194-draw-google-s-and-apple-s-sign-in-buttons-48-tall-with-their-content-centred-and-keep-one-apple-nonce-until-a-sign-in-spends-it.md) chose 48 because at a taller one it reads far larger than the labels beside it.
- Rejected: a darker `outline` token. Every field and quiet edge in both clients draws it.

## Decision

- The email button's one-pixel outline takes the stroke of Google's button in each theme: `GoogleButtonStyle`'s `stroke` in the app and `--color-google-stroke` on the web.
- The heights, the radii, the labels, the fills and Apple's button stay as they are.

This supersedes, in ADR 0264 and ADR 0265, the outline token as the email button's outline.

## Consequences

- A change to Google's stroke in its guidelines changes the email button too.

## Signs the decision was wrong

- Users take the email button for another way in through Google.
