# ADR 0280: Take `-rc.N` tags to Google Play's internal track as well as TestFlight

> Status: accepted; its one name in Play Console for a version's candidates and final build superseded by ADR-0288
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0276](0276-take-dev-and-rc-tags-to-testflight-alone-and-require-an-rc-tag-on-the-commit-of-a-final-tag.md) kept `-dev.N` and `-rc.N` tags from Google Play and named the cost: Android had no build to try before the final tag. It left `-rc.N` to be opened later.
- The owner opened Google Play to `-rc.N` tags on 2026-12-27, and widened the workload identity provider's condition to admit them. `-dev.N` tags still never reach it.
- An `-rc.N` tag and the final tag of its version build the same version name, so Play receives one name more than once. Google's documentation, read 2026-12-27, constrains the version code alone:
  - ["Version your app"](https://developer.android.com/studio/publish/versioning): an APK cannot be uploaded "with a versionCode you have already used for a previous version".
  - ["Version codes"](https://support.google.com/googleplay/android-developer/answer/17367361): `versionName` is "a string that represents the user-facing version number".
  - The Play Developer API's [`edits.tracks`](https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks): a release's name is "Not required to be unique", and is generated from the APK's `versionName` where none is set, as here.
- Play Console shows the app itself as Draft, with its setup unfinished, after the first bundle was rolled out to internal testers by hand on 2026-12-27. What was read that day:
  - Developers report that the API then refuses a completed release with "Only releases with status draft may be created on draft app" ([Microsoft Q&A 822890](https://learn.microsoft.com/en-in/answers/questions/822890/only-releases-with-status-draft-may-be-created-on)). Google's API reference and guides do not mention it.
  - Google's ["APKs and Tracks"](https://developers.google.com/android-publisher/tracks) documents a release of status `draft`, created through the API and rolled out in Play Console.
  - ["Set up an open, closed, or internal test"](https://support.google.com/googleplay/android-developer/answer/9845334): "You can start an internal test before completing app setup."
  - gradle-play-publisher 4.1.2's README: `releaseStatus` takes `DRAFT` and defaults to `COMPLETED`.
- Rejected:
  - `-rc.N` in Android's `versionName`. The two stores would name one build differently, as ADR 0276 found.
  - A closed testing track for release candidates. The service account and the plugin reach the internal track, and its testers are the ones who try a candidate.
  - Finishing the app's setup and publishing it to leave Draft first. It is expected to bring Google's review, which the internal track does not need.
  - Choosing the status in the workflow by asking Play for the app's state. It adds a path for a state that ends once.

## Decision

- An `-rc.N` tag runs the job `release-android` as a final tag does, and uploads to Google Play's internal track. The job's `if` skips `-dev.N` tags alone.
- The provider's condition admits `v<major>.<minor>.<patch>`, alone or with `-rc.N`, N from 1 with no leading zero, and so refuses a `-dev.N` tag a token.
- While the app is Draft in Play Console, the upload commits a draft release, and someone rolls it out there. The `releaseStatus` line of `app/android/app/build.gradle.kts` alone decides it; deleting the line returns to completed releases.
- The version name stays the three numbers and the version code the run number plus 1.

This supersedes ADR 0276's upload of `-rc.N` tags to TestFlight alone, and [ADR 0266](0266-sign-the-android-bundle-with-the-upload-key-and-upload-it-to-google-play-s-internal-track-from-the-version-tag-through-gradle-play-publisher-and-workload-identity-federation.md)'s completed release while the app is Draft. The rest of both stands.

## Consequences

- Internal testers get each release candidate on both platforms, on Android after a rollout by hand while the app is Draft, and the final tag's build replaces it by its higher version code.
- Play Console shows the candidates and the final build of a version under one name; the version code and the workflow run tell them apart.
- A failure in Google Cloud or Play access shows at the release candidate, before the final tag.
- Two places decide which tags reach Play, the job's `if` and the provider's condition, and a change to the tags that do takes both.

## Signs the decision was wrong

- Play refuses a draft release while the app is Draft, or a draft upload withdraws the release testers already have. The plugin sends the draft as the track's only release, and no page read says what becomes of the live one.
- Play refuses a final tag's bundle for a version name an `-rc.N` tag used.
- A `-dev.N` build reaches Google Play.
- A release candidate is promoted from the internal track in place of the final build.
