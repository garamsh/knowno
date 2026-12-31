# Release

The app's release, and the version numbers of the app and the cluster images: the `release` workflow that builds the app from a version tag and uploads it to TestFlight and to Google Play's internal track, the environment that holds its keys, the iOS signing it does through Codemagic CLI tools and the Android signing and upload through Gradle, the Google Cloud and Play access the upload uses, how to cut a release, what the owner does in App Store Connect and Play Console afterwards, and the app's iOS privacy manifest. The checks a change runs are [`ci.md`](ci.md)'s.

## Current decisions

### Version numbers of the app and the cluster images

- A version is `v<HIGH>.<MID>.<LOW>`, for the app's tags and the cluster images alike; an image's tag carries no `v`. The app and the images are numbered separately ([ADR 0272](adr/0272-number-a-version-high-mid-low-raising-low-unless-the-product-s-direction-or-structure-changes.md)).
- **LOW** rises for most versions: fixes, polish and features. A change to one part that breaks compatibility, so that its users must adapt, is LOW too. When in doubt, it is LOW.
- **MID** rises only for a decisive, broad change to the product's direction or structure.
- **HIGH** rises only when everything that exists is replaced.
- A version passes `-dev.N`, then `-rc.N`, before its final number: `v0.1.6-dev.1`, `v0.1.6-rc.1`, `v0.1.6`. The app's tags take both suffixes (§What a tag does); a cluster image is pushed as `-rc.1`, with no `-dev.N`, and [promoted](cluster-images.md) to the final number.
- Tags already pushed stay as they are.

### Devices

- The iOS app is built for the iPhone alone: `TARGETED_DEVICE_FAMILY` is `1` in every configuration ([ADR 0328](adr/0328-build-the-first-release-of-the-ios-app-for-the-iphone-alone.md)). An iPad installs it and runs it in compatibility mode, and App Review may test it there.

### What a tag does

- A release tag is `v<HIGH>.<MID>.<LOW>`, alone or with `-dev.N` or `-rc.N`, N counting from 1 with no leading zero ([ADR 0276](adr/0276-take-dev-and-rc-tags-to-testflight-alone-and-require-an-rc-tag-on-the-commit-of-a-final-tag.md)). The stores show `<HIGH>.<MID>.<LOW>` for all three.
- A pushed release tag, or the workflow run by hand from such a tag (Actions → release → Run workflow, "Use workflow from" the tag), for a tag other than `-dev.N`, starts the job `release` in `.github/workflows/release.yml` on `macos-26` with Xcode 26.6 ([ADR 0192](adr/0192-build-and-upload-the-ios-app-to-testflight-from-a-version-tag-signed-through-codemagic-cli-tools.md)).
- `make release-check` refuses every name of another form. It refuses a tag with no suffix unless an `-rc.N` tag of its version is on the same commit. An `-rc.N` tag needs no `-dev.N` tag. It refuses a tag with no release notes (§Release notes). It also refuses any tag unless:
  - `main` holds its commit, or `dev` does for a `-dev.N` tag;
  - and the whole check set passed on that commit ([`ci.md`](ci.md) §What a release needs, [ADR 0338](adr/0338-develop-on-dev-fast-forward-main-to-a-passed-commit-and-run-the-whole-set-every-four-hours.md)).
- A `-dev.N` tag is checked and nothing more: the job `dev-tag`, in no environment, runs `make release-check`, and nothing is built or reaches a store. The jobs below that build or upload skip it.
- `make release-ios` signs and builds the tagged commit, following Flutter's "Create a build archive with Codemagic CLI tools":
  1. `keychain initialize` creates a signing keychain under the runner's temporary directory.
  2. `app-store-connect fetch-signing-files app.knowno --type IOS_APP_STORE --create` fetches the App Store profile and the distribution certificate made from `IOS_DISTRIBUTION_CERT_PRIVATE_KEY`, creating either where none exists.
  3. `keychain add-certificates` adds the certificate to the signing keychain.
  4. `xcode-project use-profiles` applies the profile, on the runner only.
  5. `flutter build ipa --release --dart-define-from-file=config/dev.json` builds the ipa. That is the configuration every build is given, which reaches `api.knowno.app`. The version is the tag's without its suffix, and the build number is the run number plus 1.
- The ipa must hold that version and build number, pass `codesign --verify --strict` and carry every entitlement of `app/ios/Runner/Runner.entitlements`.
- `make release-upload` runs `app-store-connect publish` on the ipa.
- `make release-cleanup` runs in an `if: always()` step. It runs `keychain use-login`, deletes the signing keychain with `keychain delete`, and removes the steps' files.
- The job `testflight` then runs on `ubuntu-24.04`, so waiting for Apple holds no macOS runner ([ADR 0293](adr/0293-follow-a-testflight-build-in-a-job-of-its-own-on-ubuntu-until-apple-has-processed-it-and-set-its-notes-there.md)). `make release-processed` looks once a minute, for 40 minutes, for the build of the tag's version and the run's build number:
  - it sets the tag's release notes as the build's "What to Test" once App Store Connect lists it;
  - it passes once Apple has processed the build as `VALID`;
  - it fails as "Apple did not accept the build" on `INVALID` or `FAILED`, as "TestFlight is still processing" where Apple has not finished, and as "TestFlight has no release notes" where only the notes failed;
  - it logs the build's number, state and expiry date.
- The steps are `scripts/release-ios.ts`, under its grant in `scripts/grants.txt`. Its tests are `scripts/release-ios_test.ts`.
- Codemagic CLI tools are a uv project in `tools/release/`, pinned with each file's hash by `tools/release/uv.lock`. The program runs them with `uv run --project <repository>/tools/release --locked` with the project by absolute path, since a tool runs from `app/`, as `tools/fonts/` is run, and Dependabot's `uv` entry for `/tools/release` moves them.

### Release notes

- A release tag is annotated, and its message is the release notes, in Korean, that testers read ([ADR 0288](adr/0288-take-a-release-s-notes-from-its-tag-s-message-for-both-stores-and-name-the-play-release-by-its-tag.md)). Google Play shows them as the release's notes in `ko-KR`, and TestFlight as "What to Test" in `ko`.
- `make release-check` refuses a tag that is not annotated, whose message is empty or is the tag's own name, or is over 500 characters, the most Google Play takes. A signature on the tag is left out of the notes.
- `notesOf` in `scripts/release-ios.ts` reads them, for both platforms.

### The Android release

- A tag with no suffix or with `-rc.N`, in the same run, starts the job `release-android` on `ubuntu-24.04` in the environment `release` ([ADR 0266](adr/0266-sign-the-android-bundle-with-the-upload-key-and-upload-it-to-google-play-s-internal-track-from-the-version-tag-through-gradle-play-publisher-and-workload-identity-federation.md)). It runs beside the iOS job, and either fails alone.
- A `-dev.N` tag skips the whole job, as it does the iOS one, so it builds no bundle, asks Google Cloud for no token and uploads nothing to Play ([ADR 0280](adr/0280-take-rc-tags-to-google-play-s-internal-track-as-well-as-testflight.md)). The job's `if` decides this, and the provider's condition refuses such a tag a token too (§Google Cloud and Play access).
- A final tag uploads the version name its `-rc.N` tags did, under a higher version code. Play tells builds apart by the version code alone, and Play Console names each release by its tag and version code, as `1.1.3-rc.3 (77)`. Users see the version name, `1.1.3`.
- `make release-check` refuses a tag as it does for iOS.
- `make release-android` builds and checks the bundle, through `scripts/release-android.ts` under its grant in `scripts/grants.txt`, whose tests are `scripts/release-android_test.ts`:
  1. It writes the decoded `ANDROID_UPLOAD_KEYSTORE_BASE64` under the runner's temporary directory, mode 600, and drops the secret from the environment before any tool starts.
  2. `flutter build appbundle --release --dart-define-from-file=config/dev.json` builds the bundle. The version is the tag's without its suffix, and the version code is the run number plus 1, the iOS build number.
  3. The bundle must have exactly one signer, `keytool -printcert -jarfile`'s, and its SHA-256 fingerprint must be the upload key's.
  4. The keystore is removed when the step ends. A removal that fails fails the step.
- `google-github-actions/auth` exchanges the job's OIDC token for the service account and writes an external-account credentials file, which `GOOGLE_APPLICATION_CREDENTIALS` names. The job alone has `id-token: write`.
- `make release-android-upload` first writes the release's name and notes under `app/android/app/src/main/play/`, where the plugin reads them and git ignores them, through `scripts/release-android.ts`. It then runs `./gradlew :app:publishReleaseBundle` from `app/android/`. That task is gradle-play-publisher's, at the release `app/android/settings.gradle.kts` pins, configured in `app/android/app/build.gradle.kts`:
  - it uploads the bundle in `app/build/app/outputs/bundle/release/` without building it (`artifactDir`);
  - it commits a draft release to the `internal` track, since Play Console shows the app itself as Draft (§In Play Console afterwards);
  - it authenticates through Application Default Credentials, which read that file.
- Nothing in the repository promotes a release, or names a track but `internal`. No tag submits a build for review or publishes it on either store.

### Android signing

- The release build type signs with the signing config `upload` alone. It reads `ANDROID_UPLOAD_KEYSTORE` (the keystore's path), `ANDROID_UPLOAD_KEYSTORE_PASSWORD`, `ANDROID_UPLOAD_KEY_ALIAS` and `ANDROID_UPLOAD_KEY_PASSWORD` from the environment.
- A build whose tasks sign the release fails before any task runs while any of the four is unset, with "The release build signs only with the upload key" and the names. The tasks are `validateSigningRelease`, `signReleaseBundle` and `packageRelease`. So `flutter run --release` and `flutter build appbundle` need the four in the environment, and nothing falls back to the debug key.
- A debug build, `make build-apk` among them, signs with the debug key, and the upload signs nothing.
- Play App Signing signs what users download. The upload key only proves an upload is ours, and Play Console can reset it if it is lost.

### Google Cloud and Play access

- **The service account** is `github-actions-release@knowno-515411.iam.gserviceaccount.com`, in the Google Cloud project `knowno-515411`.
- **The workload identity pool** is `knowno-github-release`, and so is its OIDC provider: the form `<system>-<consumer>`, the consumer being this repository's release workflow.
  - The provider's issuer is `https://token.actions.githubusercontent.com`.
  - It maps `google.subject=assertion.sub`, `attribute.repository=assertion.repository` and `attribute.ref=assertion.ref`.
  - Its condition is `assertion.repository == 'garamsh/knowno' && assertion.ref.matches('^refs/tags/v[0-9]+[.][0-9]+[.][0-9]+(-rc[.][1-9][0-9]*)?$')`, so no other repository and no branch, pull request, `-dev.N` tag or other tag gets a token.
- `roles/iam.workloadIdentityUser` on the service account is bound to `principalSet://iam.googleapis.com/projects/<number>/locations/global/workloadIdentityPools/knowno-github-release/attribute.repository/garamsh/knowno`.
- In Play Console (Garam Apps), the service account holds one app permission on `app.knowno`, "Release apps to testing tracks". It holds no account permission and not "Release to production, exclude devices, and use Play App Signing".
- No Google key exists, so nothing rotates. Revoking the binding or the Play Console user stops the upload.

### The privacy manifest

`app/ios/Runner/PrivacyInfo.xcprivacy` is the app's own privacy manifest, a resource of the `Runner` target at the root of the bundle. `make build-ios` fails when the built app does not hold it.

- **Scope.** It states what the app and its server collect, by the privacy policy (`web/src/app/(legal)/privacy/page.tsx`) and the code, as Apple defines collect: kept longer than the request needs, by the operator or a company it sends to. A change to what is collected, why, or whether it is linked to the account changes the manifest, and the owner's App Privacy answers in App Store Connect and Data safety answers in Play Console with it.
- **Tracking.** None, and no tracking domain.
- **Linked to the account**: name, email address, user ID, photos, audio, other user content (notes, cards, public profile text, reports, blocks and the messages to 말랑이), product interaction (study and usage records), purchase history (RevenueCat's app user ID is the account's ID) and other diagnostic data (IP address and user agent in sessions and server logs, and the request records).
- **Not linked**: search history, the web searches 말랑이 makes. They reach the search provider with no account identifier, and it uses them beyond the request, hence the purpose "other".
- **Purposes.** App functionality for every type. Product interaction also personalises (the next review of each card) and is analytics (the admin area's counts of sign-ups and of users who studied). Purchase history is analytics too: RevenueCat draws its charts and customer history from it.
- **Not declared**:
  - device ID, location, contacts, payment information, advertising data, crash and performance data: the app's own code and server take none;
  - the public note search and the time zone: used for the request alone;
  - the profile picture's address from Google: under photos;
  - what an SDK collects for itself, which its own manifest states.
- **Required reason APIs.** File timestamp, `C617.1`: the Rust library and SQLite read the metadata of files in the app's container. The app's Swift code uses none.
- **SQLite's `statfs`.** The bundled SQLite (`app/third_party/sqlite/`), built for Apple, also calls `statfs` and `fstatfs`, to choose how to lock a file. That is in the disk space category, none of whose reasons covers it, so none is declared (open question below).

### Concurrency

- Runs share a group per pull request and per tag.
- A new push to a pull request cancels its dry run in progress. A release in progress is never cancelled.
- GitHub cancels a pending run when a newer one joins its group, so a newer run of the same tag cancels an older pending one.
- Releases of different tags run side by side.

### The environment and its secrets

- The job `release` runs in the GitHub environment `release`. Its deployment rule admits only tags matching `v*`, so no branch, and no pull request, reaches the environment's secrets.
- It reads four secrets from that environment:
  - `APP_STORE_CONNECT_KEY_P8`, the `.p8`'s contents, from a key with the App Manager role;
  - `APP_STORE_CONNECT_KEY_ID`;
  - `APP_STORE_CONNECT_ISSUER_ID`;
  - `IOS_DISTRIBUTION_CERT_PRIVATE_KEY`, an RSA 2048 private key in PEM, from which the distribution certificate is made.
- The job `testflight` is bound to the same environment and reads the first three.
- The job `release-android` is bound to the same environment and reads four more secrets:
  - `ANDROID_UPLOAD_KEYSTORE_BASE64`, the upload keystore's bytes in base64;
  - `ANDROID_UPLOAD_KEYSTORE_PASSWORD`;
  - `ANDROID_UPLOAD_KEY_ALIAS`;
  - `ANDROID_UPLOAD_KEY_PASSWORD`.
- It also reads three of the environment's variables, which are not secret:
  - `GCP_PROJECT_NUMBER`, `knowno-515411`'s number;
  - `GCP_WORKLOAD_IDENTITY_POOL`, `knowno-github-release`;
  - `GCP_WORKLOAD_IDENTITY_PROVIDER`, `knowno-github-release`.
- **Key files:** each key is written to the runner's temporary directory, mode 600, only for the step that needs it. Its contents leave the environment before any tool starts.
- **Removal:** every key file is removed when the step ends. A removal that fails is reported and fails the step, after the step's own error.
- **Fetched certificates:** they are deleted once they are in the signing keychain.
- **The signing keychain:** it holds the certificate's private key from `make release-ios` until `make release-cleanup` deletes it at the end of the job.
- The repository holds no key, certificate, profile, team or export options. `project.pbxproj` holds no signing settings: `xcode-project use-profiles` writes them on the runner alone.

### The distribution certificate

- A run creates a distribution certificate only where the team holds none signed by `IOS_DISTRIBUTION_CERT_PRIVATE_KEY`, so every run after the first reuses one. The team's is `SXTR5TZ9RY`, with the App Store profile `MQNKD5L8P3`. #741's dry run created both through the App Manager key (run 41825198633, 2026-11-04), and the next run reused them (run 41826451786).
- A standard account holds at most 3 distribution certificates, by Codemagic's help article (ADR 0192). If the team holds 3 and none matches the key, the run fails before signing with "You already have a current Distribution certificate or a pending certificate request". The owner deletes an unused certificate in the developer portal.
- An expired certificate that Apple still lists would be reused and fail signing. Revoking it lets the next run create a new one from the same key.

### Dry run

- A pull request runs the job `dry-run` when it changes any of these: `.github/workflows/release.yml`, `Makefile`, `scripts/release-ios.ts`, `scripts/grants.txt`, `scripts/process.ts`, `scripts/run.sh` or `tools/release/`.
- The job runs in no environment and reads no secret:
  - it installs the locked tools with `uv sync --locked`;
  - `make release-ios` with no tag runs `xcode-project --version` through the locked tools from `app/`, the directory the signed build runs them from, so a tool path that fails there fails in the pull request;
  - `make release-ios` with no tag builds the app unsigned as 0.0.0 with `flutter build ipa --no-codesign`;
  - it checks the archive's version and build number.
- So it runs on pull requests from forks and Dependabot too. It signs and uploads nothing, so signing is tested only by a release. It is not a required check.

### Android dry run

- The same pull requests, and those changing `scripts/release-android.ts`, `app/android/settings.gradle.kts` or `app/android/app/build.gradle.kts`, run the job `dry-run-android`. The iOS dry run runs on them too.
- The job runs in no environment and reads no secret:
  - `make release-android` with no tag first runs `flutter build appbundle` with no key, which must fail with the Gradle refusal;
  - it then makes a PKCS12 key valid for one day with `keytool -genkeypair`, builds 0.0.0 signed with it, and checks the signer as a release does;
  - `make release-android-upload` with no tag runs `./gradlew --dry-run :app:publishReleaseBundle`, which builds the upload's task graph with no key and runs none of it, so a graph that signs fails. It writes no name or notes.
- It uploads nothing and reaches no Google account, so Play's acceptance and the federation are tested only by a release. It is not a required check.
- Dependabot's `gradle` entry for `/app/android` moves gradle-play-publisher alone, and runs this dry run.

### Cutting a release

1. Land the release's changes on `dev` through pull requests. Once `ci (full)` has passed on a commit, move `main` to it with `make promote-main COMMIT=<commit>` ([`ci.md`](ci.md) §Moving `main`).
2. Choose the number (§Version numbers of the app and the cluster images).
3. Tag and push: `-dev.N` on a commit of `dev`, then `-rc.N` on a commit of `main`. Write what changed for testers in Korean, at most 500 characters, as its message (§Release notes): `git tag -a v<HIGH>.<MID>.<LOW>-rc.1 <commit>`, which opens an editor that drops lines starting with `#`, and `git push origin v<HIGH>.<MID>.<LOW>-rc.1`. Or run the `release` workflow by hand from that tag. A `-dev.N` tag is checked alone, an `-rc.N` tag uploads to TestFlight and Play's internal track.
4. When a release candidate passes, tag its commit `v<HIGH>.<MID>.<LOW>` the same way and push that. It builds again, under a new build number, and reaches TestFlight and Play's internal track. On Play, roll each upload out by hand (§In Play Console afterwards).
5. Watch each run. A refused tag uploads nothing. Delete it, fix what the refusal names, and tag again. The job `testflight` uploads nothing, so rerun it alone where it fails as "TestFlight is still processing" or "TestFlight has no release notes".
6. A rerun of a failed job keeps its run number. A version whose upload succeeded needs a new run, since App Store Connect refuses a build number twice and Play refuses a version code twice. Rerun only the failed job: a rerun of all jobs uploads the platform that succeeded again, and that store refuses it.

### In App Store Connect afterwards

- The build appears under TestFlight once processed, which the job `testflight` waits for, and Apple emails when it does. Internal testers can install it. Where Apple does not accept it, the email and App Store Connect say why.
- External testers need it added to their group, and the first build of a version goes through beta review.
- Export compliance is answered by `ITSAppUsesNonExemptEncryption` `false` in `app/ios/Runner/Info.plist`.
- Submitting for App Review stays the owner's: create the version, choose the build, write its notes, and submit.

### In Play Console afterwards

- The build appears under Testing, Internal testing, as a draft release. Internal testers get it once someone opens the release there and rolls it out. An internal test needs no finished app setup and no review.
- Play takes a draft release while Play Console shows the app itself as Draft, and testers keep the release they have until the new one is rolled out. `v1.1.3-rc.2` (version code 76) showed both on 2026-12-27.
- The upload is a draft release because the API is reported to refuse a completed one on an app that is Draft, which was not tried ([ADR 0280](adr/0280-take-rc-tags-to-google-play-s-internal-track-as-well-as-testflight.md)). Once the app leaves Draft, deleting the `releaseStatus` line in `app/android/app/build.gradle.kts` makes each upload a completed release, which testers get with no step by hand.
- Promotion to closed or open testing, or to production, stays the owner's, by hand in Play Console. The service account cannot release to production.

### The one-time Android setup

All of it was done on 2026-12-27: the upload key, the Google Cloud side, the service account's Play Console access, the environment's secrets and variables, and the first bundle, rolled out to internal testers. The steps below are how each part is made again. Run the `gcloud` commands as an owner of `knowno-515411`.

1. **The upload key** is an RSA 2048 key in a PKCS12 keystore under the alias `upload`, kept outside the repository. A PKCS12 keystore has one password, so `ANDROID_UPLOAD_KEYSTORE_PASSWORD` and `ANDROID_UPLOAD_KEY_PASSWORD` hold the same value. A lost key is replaced by a new one, whose certificate Play Console takes in an upload key reset:

   ```sh
   keytool -genkeypair -v -keystore upload-keystore.p12 -storetype PKCS12 -keyalg RSA \
     -keysize 2048 -validity 10000 -alias upload
   ```

2. **The app in Play Console** (Garam Apps) is `app.knowno`.
3. **The first bundle was uploaded by hand, which enrolled the app in Play App Signing.** gradle-play-publisher's README requires this, since the API cannot register an app.
   1. Build the bundle signed with the upload key. The `read` prompt keeps the password out of the shell's history, and `GRADLE_OPTS` starts no Gradle daemon that would outlive the build holding it:

      ```sh
      read -rs ANDROID_UPLOAD_KEYSTORE_PASSWORD
      export ANDROID_UPLOAD_KEYSTORE_PASSWORD ANDROID_UPLOAD_KEY_PASSWORD="$ANDROID_UPLOAD_KEYSTORE_PASSWORD"
      export ANDROID_UPLOAD_KEYSTORE="$PWD/upload-keystore.p12" ANDROID_UPLOAD_KEY_ALIAS=upload
      export GRADLE_OPTS=-Dorg.gradle.daemon=false
      cd app && flutter build appbundle --release --dart-define-from-file=config/dev.json \
        --build-name=1.0.0 --build-number=1
      ```

   2. In Play Console, under Testing, Internal testing, create a release and accept Play App Signing with a key Google generates.
   3. Upload the `.aab` from `app/build/app/outputs/bundle/release/`, and roll it out to internal testers.
   - Version code 1 stays below every tag's, which is the run number plus 1. No tag is `v1.0.0`, so the version name is no other build's.
4. **Enable the APIs** the federation and the upload use, where they are not enabled already:

   ```sh
   gcloud services enable iam.googleapis.com iamcredentials.googleapis.com \
     sts.googleapis.com androidpublisher.googleapis.com --project=knowno-515411
   ```

5. **Create the workload identity pool and its OIDC provider:**

   ```sh
   gcloud iam workload-identity-pools create knowno-github-release \
     --project=knowno-515411 --location=global \
     --display-name="knowno GitHub release workflow"

   gcloud iam workload-identity-pools providers create-oidc knowno-github-release \
     --project=knowno-515411 --location=global \
     --workload-identity-pool=knowno-github-release \
     --display-name="knowno GitHub release workflow" \
     --issuer-uri="https://token.actions.githubusercontent.com" \
     --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
     --attribute-condition="assertion.repository == 'garamsh/knowno' && assertion.ref.matches('^refs/tags/v[0-9]+[.][0-9]+[.][0-9]+(-rc[.][1-9][0-9]*)?$')"
   ```

6. **Let the repository's release tags impersonate the service account:**

   ```sh
   PROJECT_NUMBER=$(gcloud projects describe knowno-515411 --format='value(projectNumber)')
   gcloud iam service-accounts add-iam-policy-binding \
     github-actions-release@knowno-515411.iam.gserviceaccount.com \
     --project=knowno-515411 --role=roles/iam.workloadIdentityUser \
     --member="principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/knowno-github-release/attribute.repository/garamsh/knowno"
   ```

7. **Grant the service account Play Console access.**
   1. In Play Console (Garam Apps), go to Users and permissions, then Invite new users.
   2. Enter `github-actions-release@knowno-515411.iam.gserviceaccount.com`.
   3. Grant no account permission. Under App permissions, add `app.knowno` with "Release apps to testing tracks" alone.
8. **Set the four secrets and the three variables in the environment `release`:**

   ```sh
   base64 < upload-keystore.p12 | gh secret set ANDROID_UPLOAD_KEYSTORE_BASE64 --env release --repo garamsh/knowno
   gh secret set ANDROID_UPLOAD_KEYSTORE_PASSWORD --env release --repo garamsh/knowno
   gh secret set ANDROID_UPLOAD_KEY_ALIAS --env release --repo garamsh/knowno --body upload
   gh secret set ANDROID_UPLOAD_KEY_PASSWORD --env release --repo garamsh/knowno
   gh variable set GCP_PROJECT_NUMBER --env release --repo garamsh/knowno --body "$PROJECT_NUMBER"
   gh variable set GCP_WORKLOAD_IDENTITY_POOL --env release --repo garamsh/knowno --body knowno-github-release
   gh variable set GCP_WORKLOAD_IDENTITY_PROVIDER --env release --repo garamsh/knowno --body knowno-github-release
   ```

   - `gh secret set` with no `--body` prompts for the value.
   - The program strips the line breaks `base64` wraps with.

## Rationale

- [ADR 0306](adr/0306-run-what-a-change-reaches-before-its-merge-the-whole-set-on-main-after-it-and-release-only-a-commit-it-passed-on.md) records why a tag needs the whole check set on its own commit.
- [ADR 0272](adr/0272-number-a-version-high-mid-low-raising-low-unless-the-product-s-direction-or-structure-changes.md) records why LOW is the default and what MID and HIGH are kept for.
- [ADR 0276](adr/0276-take-dev-and-rc-tags-to-testflight-alone-and-require-an-rc-tag-on-the-commit-of-a-final-tag.md) records why the stores show no suffix, why only a final tag needs an earlier tag, and why `-dev.N` tags first stopped at TestFlight.
- [ADR 0338](adr/0338-develop-on-dev-fast-forward-main-to-a-passed-commit-and-run-the-whole-set-every-four-hours.md) records why `-dev.N` tags come from `dev` and reach no store.
- [ADR 0280](adr/0280-take-rc-tags-to-google-play-s-internal-track-as-well-as-testflight.md) records why `-rc.N` tags reach Play's internal track too, why a version name may be uploaded there more than once, and why an upload is a draft release while the app is Draft.
- [ADR 0288](adr/0288-take-a-release-s-notes-from-its-tag-s-message-for-both-stores-and-name-the-play-release-by-its-tag.md) records why a tag's message is the release notes, why a tag without one is refused rather than given a fixed sentence, and why Play Console names a release by its tag.
- [ADR 0293](adr/0293-follow-a-testflight-build-in-a-job-of-its-own-on-ubuntu-until-apple-has-processed-it-and-set-its-notes-there.md) records why a build is followed on Ubuntu in a job of its own, why a wait that runs out fails, and why the notes are set before Apple has finished.
- [ADR 0192](adr/0192-build-and-upload-the-ios-app-to-testflight-from-a-version-tag-signed-through-codemagic-cli-tools.md) records:
  - the documentation read, and why signing follows Flutter's Codemagic CLI tools section rather than cloud signing, fastlane match or Xcode Cloud;
  - why the keys live in an environment only `v*` tags reach, and why the dry run builds unsigned;
  - why the build number is the run number plus 1, and why App Review stays manual.

- [ADR 0266](adr/0266-sign-the-android-bundle-with-the-upload-key-and-upload-it-to-google-play-s-internal-track-from-the-version-tag-through-gradle-play-publisher-and-workload-identity-federation.md) records:
  - the documentation and source read, and why the upload goes through gradle-play-publisher rather than Codemagic CLI tools' `google-play`, which refuses all but a service account key;
  - why CI authenticates through Workload Identity Federation with no Google key, and how the pool admits only this repository's release tags;
  - why a release build without the upload key fails rather than signing with the debug key;
  - why both platforms release from one run, and why only the internal track is reached.

## Open questions

- SQLite's `statfs` and `fstatfs` have no listed reason, and `sqlite3.framework` and `rust_lib_knowno.framework`, built as Dart native assets, carry no manifest of their own ([simolus3/sqlite3.dart#410](https://github.com/simolus3/sqlite3.dart/issues/410), [dart-lang/native#878](https://github.com/dart-lang/native/issues/878)). Apple asks for one in the bundle holding the library ([forum answer by DTS](https://developer.apple.com/forums/thread/861564)). Whether App Store Connect refuses or warns is not known.
