# ADR 0288: Take a release's notes from its tag's message for both stores, and name the Play release by its tag

> Status: accepted; its TestFlight notes set by the upload's job superseded by ADR-0289
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- `v1.1.3-rc.2` (version code 76) was the first upload by the workflow to reach Google Play's internal testers. Its release notes were the first bundle's, written by hand in Play Console: gradle-play-publisher 4.1.2, given none, copies the previous release's (README, "Uploading release notes").
- Play Console named it by the version name, `1.1.3`, as [ADR 0280](0280-take-rc-tags-to-google-play-s-internal-track-as-well-as-testflight.md) accepted, so a version's candidates and its final build look alike there. A release's name is shown in Play Console alone, and the plugin's README limits it to 50 characters.
- The plugin's README limits release notes to 500 characters.
- Codemagic CLI tools 0.70.2, already used for the iOS upload with a key of the App Manager role, set TestFlight's "What to Test" through `app-store-connect publish --whats-new`. By its source, it then waits for the uploaded build to appear, 10 minutes at most, and not for it to be processed.
- `actions/checkout` 7.0.1, by its source, fetches an annotated tag as the tag, so the job reads its message from the clone.
- Rejected:
  - A fixed sentence where a tag has no notes. Testers would again read a text that says nothing of the build, and nobody would notice.
  - A notes file in the repository. A release candidate is a tag on a commit that already landed, so its notes would need a pull request and a CI run of their own.
  - Notes written by a generator from the pull requests since the last tag. Their titles are in English and written for contributors.
  - Cutting long notes at the limit. It would publish a sentence cut in half.

## Decision

- A release tag is annotated, and its message is the release notes, in Korean. Google Play shows it as the release's notes in `ko-KR`, and TestFlight as "What to Test" in `ko`.
- `make release-check` refuses any release tag, `-dev.N` tags included, whose message is missing, is the tag's own name, or is over 500 characters, so nothing is built or uploaded.
- TestFlight's notes are set in a run of the tool after the upload's. Their failure is a warning and does not fail the job: App Store Connect refuses a build number twice, so a rerun could not pass.
- The release's name in Play Console is the tag without its `v`, then the version code: `1.1.3-rc.3 (77)`. The version name users see stays `1.1.3`.

This supersedes ADR 0280's one name in Play Console for a version's candidates and its final build. The rest of it stands.

## Consequences

- Each upload tells its testers what changed, and the candidates of a version are told apart in Play Console.
- Whoever tags writes the notes first. A tag made without them is deleted and made again.
- The final tag needs notes of its own, which may repeat its candidate's.
- A tag pushed before this decision whose message is its name cannot be released again.
- The iOS job holds its macOS runner up to 10 minutes longer. A build whose notes were not set is on TestFlight without them until someone writes them there.

## Signs the decision was wrong

- Tags are pushed with a filler message to pass the check.
- Builds reach TestFlight without their notes more than rarely.
- Testers of one store need notes the other's do not.
