.PHONY: lint format test build ci lint-repo lint-code bridge test-app design-shots test-db test-sync test-web test-web-unit test-web-e2e test-web-e2e-changed build-ios build-apk build-engine-web preview-migrations brand release-check release-ios release-upload release-processed release-cleanup release-android release-android-upload promote-main

# lint and test are each the sum of their parts, run in this order. CI runs the parts as parallel
# jobs, on a pull request those that read what it changes (docs/architecture/ci.md); lint-repo reads
# only the repository's files and needs no toolchain, so CI runs it on every pull request.

# Every Dart file under app/ that git tracks or would track; ignored output such as
# build/ and .dart_tool/ stays out. Printed beside each count so the coverage reads true.
DART_SCOPE := git ls-files --cached --others --exclude-standard -- '*.dart'
DART_FILES = files=$$($(DART_SCOPE)); \
	if [ -z "$$files" ]; then echo "no Dart file was selected by: $(DART_SCOPE)" >&2; exit 1; fi

# The same selection for Rust files under each crate; target/ is ignored output.
RUST_SCOPE := git ls-files --cached --others --exclude-standard -- '*.rs'
RUST_FILES = files=$$($(RUST_SCOPE)); \
	if [ -z "$$files" ]; then echo "no Rust file was selected by: $(RUST_SCOPE)" >&2; exit 1; fi
# The engine crate, the bridge crate flutter_rust_bridge builds into the app, and the
# engine as WebAssembly for the web app, which cargo builds for wasm32-unknown-unknown.
RUST_CRATES := engine app/rust engine-wasm
# Every target cargo compiles for the crate's Cargo.toml, as "<kind> <name>".
RUST_TARGETS := cargo metadata --no-deps --format-version 1 | jq -r '.packages[].targets[] | "\(.kind[0]) \(.name)"'

# The configuration every build and test run is given, relative to app/ (ADR 0006).
APP_CONFIG := --dart-define-from-file=config/dev.json

# What make build produces, relative to app/, and the bridge crate library each must hold.
APK := build/app/outputs/flutter-apk/app-debug.apk
IOS_APP := build/ios/iphonesimulator/Runner.app
# The committed pins of the Swift packages the iOS build resolves, relative to app/; the build fails
# when it changed either.
IOS_PACKAGE_RESOLVED := ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved \
	ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
BRIDGE_LIB := rust_lib_knowno
# What make build builds, set on the command line: all (the default), or ios for the iOS simulator
# app alone, which CI's macOS job builds; CI's ubuntu jobs build the rest.
BUILD := all
ifeq ($(filter $(BUILD),all ios),)
$(error BUILD is "$(BUILD)"; it is all or ios)
endif

lint: lint-repo lint-code

lint-repo:
	scripts/run.sh check-secrets
	scripts/run.sh check-ios-client-id
	scripts/run.sh check-markdown-links
	scripts/run.sh check-functions-declared

lint-code:
	scripts/run.sh check-generated
	scripts/run.sh check-migration-order
	scripts/run.sh deno lint
	scripts/run.sh web lint
	cd app && $(DART_FILES); \
	flutter analyze $$files && \
	echo "analyzed $$(echo "$$files" | wc -l | tr -d ' ') Dart files in app/, selected by: $(DART_SCOPE)"
	for crate in $(RUST_CRATES); do \
		(cd $$crate && cargo clippy --locked --all-targets -- -D warnings) || exit 1; \
		targets=$$(cd $$crate && $(RUST_TARGETS)); \
		if [ -z "$$targets" ]; then echo "cargo selected no target in $$crate/" >&2; exit 1; fi; \
		echo "clippy checked $$(echo "$$targets" | wc -l | tr -d ' ') cargo targets in $$crate/, selected by cargo --all-targets:"; \
		echo "$$targets"; \
	done

format:
	scripts/run.sh deno format
	scripts/run.sh web format
	cd app && $(DART_FILES); \
	dart format --output=none --set-exit-if-changed $$files && \
	echo "format checked $$(echo "$$files" | wc -l | tr -d ' ') Dart files in app/, selected by: $(DART_SCOPE)"
	for crate in $(RUST_CRATES); do \
		(cd $$crate && $(RUST_FILES); \
		edition=$$(sed -n 's/^edition = "\(.*\)"/\1/p' Cargo.toml); \
		rustfmt --edition "$$edition" --check $$files && \
		echo "format checked $$(echo "$$files" | wc -l | tr -d ' ') Rust files in $$crate/, selected by: $(RUST_SCOPE)") || exit 1; \
	done

test: test-app test-db test-sync test-web

# flutter test loads the bridge library from here, in test-app and in test-sync's stack tests.
bridge:
	cd app/rust && cargo build --locked --release && \
	echo "built the bridge library into app/rust/target/release/, where flutter_rust_bridge loads it under flutter test"

test-app: bridge
	cd app && flutter test --reporter expanded $(APP_CONFIG) && \
	echo "ran the tests flutter test selects by default: app/test/**/*_test.dart"
	cd engine && cargo test --locked && \
	echo "ran the tests cargo test selects by default in engine/: unit tests in src/, engine/tests/*.rs, doc tests"
	scripts/run.sh wasm-bindgen test

# Writes docs/architecture/design/images/ from the components, where test-app checks them
# (docs/architecture/design/checks.md). Not part of make ci: it writes, test-app checks.
design-shots: bridge
	cd app && flutter test --update-goldens $(APP_CONFIG) test/screenshots/design_shots_test.dart && \
	echo "wrote the images in docs/architecture/design/images/: the frames app/test/screenshots/design_shots_test.dart draws"

test-db:
	scripts/run.sh test-db
	scripts/run.sh test-migration-preview
	scripts/run.sh deno test

# Writes the brand's SVGs and PNGs and the mascot's moving parts from tools/brand/, then the launcher
# icons and the splash from them. Not part of make ci, which checks them through scripts/run.sh web lint. Revert the two edits the
# generators make beyond their output (docs/architecture/design/brand.md).
brand:
	node tools/brand/generate.mjs
	cd app && dart run flutter_launcher_icons && dart run flutter_native_splash:create

# Writes $(PREVIEW).json and $(PREVIEW).md: what the migrations this branch adds do to dev's
# schema holding supabase/preview-seed.sql (server.md). Not part of make ci: it reports, it checks nothing.
# The temporary directory by its real path, the one scripts/migration-preview.ts may write in.
PREVIEW := $(shell cd "$${TMPDIR:-/tmp}" && pwd -P)/migration-preview
preview-migrations:
	scripts/run.sh migration-preview $(PREVIEW)

# Moves main to COMMIT, a commit of dev that ci (full) passed on, as a fast-forward, on the gh of
# whoever runs it (ci.md). Not part of make ci: it moves a branch.
promote-main:
	scripts/run.sh promote-main "$(COMMIT)"

# The release workflow's steps (release.md), each reading the environment: TAG, the tag to release;
# RUN, the workflow's run number; GITHUB_REPOSITORY; the App Store Connect key; and the distribution
# certificate's private key. Not part of make ci: they sign and upload. release-ios with TAG unset
# is a dry run that builds unsigned and reads no key; release-cleanup restores the login keychain
# and deletes the signing keychain.
release-check:
	scripts/run.sh release-ios check "$$TAG"

release-ios:
	scripts/run.sh release-ios build "$$RUN" $(APP_CONFIG) "$${TAG:-}"

release-upload:
	scripts/run.sh release-ios upload

# Reads TAG, RUN and the App Store Connect key, and waits 40 minutes at most.
release-processed:
	scripts/run.sh release-ios processed "$$RUN" "$$TAG" 40

release-cleanup:
	scripts/run.sh release-ios cleanup

# The Android release's steps (release.md), each reading the environment: TAG and RUN, as above; for
# release-android, the upload keystore base64-encoded, its password, and the key's alias and
# password; for release-android-upload, the credentials file google-github-actions/auth writes. Not
# part of make ci: they sign and upload. With TAG unset, release-android is a dry run that signs with
# a key made for the run, and release-android-upload lists the tasks the upload runs and runs none.
release-android:
	scripts/run.sh release-android build "$$RUN" $(APP_CONFIG) "$${TAG:-}"

release-android-upload:
	if [ -n "$${TAG:-}" ]; then \
		scripts/run.sh release-android listing "$$RUN" "$$TAG" && \
		cd app/android && ./gradlew :app:publishReleaseBundle && \
		echo "uploaded the bundle in app/build/app/outputs/bundle/release/ to Google Play's internal track, under the tag's name and notes"; \
	else \
		cd app/android && ./gradlew --dry-run :app:publishReleaseBundle && \
		echo "listed the tasks :app:publishReleaseBundle runs, none of them signing; no tag was given, so nothing was uploaded"; \
	fi

test-sync: bridge
	scripts/run.sh test-sync

test-web: test-web-unit test-web-e2e

test-web-unit:
	scripts/run.sh web test

test-web-e2e:
	scripts/run.sh web e2e
	scripts/run.sh test-web

# The e2e specs that differ from $(BASE), or import a file that does, against the local stack. Not part
# of make ci, whose test-web-e2e runs every spec; it fails where no spec was selected.
BASE := origin/dev
test-web-e2e-changed:
	scripts/run.sh web install
	scripts/run.sh test-web --only-changed=$(BASE)

# build is the sum of its parts, which CI runs as parallel jobs.
ifeq ($(BUILD),all)
build: build-ios build-apk build-engine-web
else
build: build-ios
	echo "skipped the Android APK, engine, WebAssembly and web app builds: BUILD=$(BUILD)"
endif

build-ios:
	if [ "$$(uname -s)" = Darwin ]; then \
		cd app && flutter build ios --simulator --debug --no-codesign $(APP_CONFIG) && \
		test -f $(IOS_APP)/Frameworks/$(BRIDGE_LIB).framework/$(BRIDGE_LIB) && \
		echo "built the unsigned iOS simulator app app/$(IOS_APP), holding $(BRIDGE_LIB).framework" && \
		[ "$$(plutil -convert xml1 -o - ios/Runner/PrivacyInfo.xcprivacy)" = "$$(plutil -convert xml1 -o - $(IOS_APP)/PrivacyInfo.xcprivacy)" ] && \
		echo "the app holds ios/Runner/PrivacyInfo.xcprivacy at its root" && \
		{ git --no-pager diff --exit-code -- $(IOS_PACKAGE_RESOLVED) || { \
			echo "the build changed the Package.resolved pins above; re-resolve both files as docs/architecture/account.md §Configuration states (\"The mover is the PM\") and commit them" >&2; exit 1; }; } && \
		echo "the build left both Package.resolved files under app/ios/ unchanged"; \
	elif [ $(BUILD) = ios ]; then \
		echo "BUILD=ios builds the iOS simulator app alone, which needs macOS, and this host is $$(uname -s)" >&2; exit 1; \
	else \
		echo "skipped the iOS simulator build: it needs macOS, and this host is $$(uname -s)"; \
	fi

build-apk:
	cd app && flutter build apk --debug $(APP_CONFIG) || exit 1; \
	libs=$$(unzip -Z1 $(APK) 'lib/*/lib$(BRIDGE_LIB).so'); \
	if [ -z "$$libs" ]; then echo "app/$(APK) holds no lib$(BRIDGE_LIB).so" >&2; exit 1; fi; \
	echo "built the debug APK app/$(APK), holding the bridge library for $$(echo "$$libs" | wc -l | tr -d ' ') ABIs:"; \
	echo "$$libs"

build-engine-web:
	cd engine && cargo build --locked && \
	RUSTDOCFLAGS='-D warnings' cargo doc --locked --no-deps && \
	echo "built the library crate knowno_engine and its rustdoc from engine/Cargo.toml"
	cd engine-wasm && cargo build --locked --release && \
	RUSTDOCFLAGS='-D warnings' cargo doc --locked --no-deps && \
	echo "built the crate knowno_engine_wasm for wasm32-unknown-unknown and its rustdoc from engine-wasm/Cargo.toml"
	scripts/run.sh web build

ci: lint format test build
