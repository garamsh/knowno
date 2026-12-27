# ADR 0276: Take `-dev.N` and `-rc.N` tags to TestFlight alone, and require an `-rc.N` tag on the commit of a final tag

> Status: accepted; its `-rc.N` tags kept from Google Play superseded by ADR-0280; its upload of a `-dev.N` tag to TestFlight, and a `-dev.N` tag's commit on `main`, superseded by ADR-0338
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A version passes `-dev.N`, then `-rc.N`, before its final number ([ADR 0272](0272-number-a-version-high-mid-low-raising-low-unless-the-product-s-direction-or-structure-changes.md)). The release took `v<major>.<minor>.<patch>` alone ([ADR 0192](0192-build-and-upload-the-ios-app-to-testflight-from-a-version-tag-signed-through-codemagic-cli-tools.md)), and built both platforms from it ([ADR 0266](0266-sign-the-android-bundle-with-the-upload-key-and-upload-it-to-google-play-s-internal-track-from-the-version-tag-through-gradle-play-publisher-and-workload-identity-federation.md)).
- Apple's `CFBundleShortVersionString` is three period-separated integers ([reference](https://developer.apple.com/documentation/bundleresources/information-property-list/cfbundleshortversionstring)). Flutter 3.47.7 rewrites an iOS build name of another form (`validatedBuildNameForPlatform`, `packages/flutter_tools/lib/src/build_info.dart`): `1.2.3-rc.1` becomes `1.2.3.1`.
- The owner decided that `-dev.N` and `-rc.N` tags do not reach Google Play for now, that `-dev.N` tags never do, and that `-rc.N` tags may later.
- Rejected:
  - A suffix in Android's `versionName`, which takes any string. The two stores would name one build differently.
  - Requiring a `-dev.N` tag before an `-rc.N` tag. A fix after a release candidate would need two tags, and two TestFlight uploads, on its commit, and nothing ships from a `-dev.N` build.
  - Promoting the release candidate's build in place of building the final tag again. It needs a second path through the workflow, and the stores already let the owner submit the candidate's build, which shows the same version.

## Decision

- A release tag is `v<major>.<minor>.<patch>`, alone or with `-dev.N` or `-rc.N`, N from 1. The stores show the three numbers, and the build number is the run number plus 1 for every tag.
- `make release-check` refuses a tag with no suffix unless an `-rc.N` tag of its version is on the same commit.
- A tag with a suffix uploads to TestFlight alone: the job `release-android` is skipped by its `if`.
- No tag submits a build for review or publishes it.

## Consequences

- TestFlight shows the `-dev.N`, `-rc.N` and final builds of a version under one version number; the build number and the workflow run tell them apart.
- The check reads that an `-rc.N` tag exists, not that its release succeeded or that anyone tried the build.
- Android has no build to try before the final tag.
- Opening Play to `-rc.N` takes the job's `if` and the Google Cloud provider's condition.

## Signs the decision was wrong

- A build is submitted or handed to testers as the candidate and turns out to be a `-dev.N` build of the same version.
- A final tag is pushed with an `-rc.N` tag added just to pass the check, on a commit nobody tried.
- A fault appears in the Android app that a release candidate on Play would have shown.
