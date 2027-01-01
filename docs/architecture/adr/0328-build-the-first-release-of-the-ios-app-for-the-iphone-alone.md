# ADR 0328: Build the first release of the iOS app for the iPhone alone

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner decided on 2026-12-27 that the first release of the iOS app supports the iPhone alone, and that screens made for the iPad come in a later version.
- The app was built for both: `TARGETED_DEVICE_FAMILY` was `1,2`.
- Apple's [Technical Q&A QA1623](https://developer.apple.com/library/archive/qa/qa1623/_index.html), read on 2026-12-27, dated 2012-09-18 and in the archive Apple no longer updates: an update that runs on fewer devices than the version in the App Store cannot be uploaded ("Bundles must continue to support any devices previously supported"). So an iPad supported by the first release could not be dropped later, while it can be added later. The same document says an app targeted at the iPhone still runs on an iPad in compatibility mode. No current Apple page stating the upload rule was found.
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) 2.4.1: "iPhone apps should run on iPad whenever possible."
- Rejected: releasing for both and fitting the screens afterwards, which fixes iPad support before its screens exist.

## Decision

`TARGETED_DEVICE_FAMILY` is `1`, and `Info.plist` holds no iPad-only key.

The app icon set keeps the sizes `flutter_launcher_icons` generates, the iPad's among them.

## Consequences

- An iPad runs the iPhone app in compatibility mode, so the app has to work there.
- Adding the iPad later is an ordinary update, and cannot be undone once released.

## Signs the decision was wrong

- App Review refuses the app for how it behaves on an iPad.
