# PathPlayer — agent notes

Folder-based Jellyfin music player (Flutter, Android). First read `PLAN.md`,
`README.md`, and `TODO.md`. `PLAN.md` is the original multi-phase spec and
predates the current app (now v7.x) — when it disagrees with the code or README,
trust the code.

## Toolchain: use the vendored Flutter SDK

`.flutter/` is a gitignored, vendored Flutter SDK. Always call the binary inside
it, never a system `flutter`/`dart`:

- `.flutter/flutter/bin/flutter …`
- `.flutter/flutter/bin/dart …`

If `.flutter/` is absent it must be provided/downloaded before any build or test
runs (project expects Flutter `stable`, see `.metadata`).

## Commands

- Dependencies: `.flutter/flutter/bin/flutter pub get`
- Analyze: `.flutter/flutter/bin/flutter analyze`
- Tests: `.flutter/flutter/bin/flutter test` — pure Dart widget/unit tests, no
  device needed. One file / one test:
  `.flutter/flutter/bin/flutter test test/jellyfin_test.dart` (add
  `--plain-name '<name>'` to narrow further).
- Debug APK — required after every code change:
  `.flutter/flutter/bin/flutter build apk --debug`
  → `build/app/outputs/flutter-apk/app-debug.apk`
- Run/install on device: `.flutter/flutter/bin/flutter run`, or
  `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
- Integration smoke test (needs a reachable server): export `JELLYFIN_URL`,
  `JELLYFIN_USER`, `JELLYFIN_PASSWORD`, then
  `.flutter/flutter/bin/dart run tool/test_jellyfin.dart`.

There is no CI for analyze/test; the only workflow is the tag-driven release.

## Release (tag-driven)

`.github/workflows/release.yml` fires ONLY on `v*` tags — pushing a branch never
releases. Routine: bump `version` in `pubspec.yaml` → commit → push branch →
`git tag vX.Y.Z` on the release commit → `git push origin vX.Y.Z`. CI signs with
repo secrets (`KEYSTORE_BASE64`, `KEY_STORE_PASSWORD`, `KEY_PASSWORD`,
`KEY_ALIAS`) and publishes the APK as a GitHub release. Local release builds need
`android/key.properties` (gitignored) pointing at an `android/*.jks` keystore.

## Architecture (not obvious from filenames)

- Layering: Riverpod state (`lib/providers`) → Dio client
  (`lib/services/jellyfin_api.dart`) → just_audio + audio_service engine
  (`lib/audio`). UI in `lib/screens`, shared widgets in `lib/widgets`.
- Auth is a state machine in `lib/providers/auth_controller.dart`. The real
  `Dio`, `JellyfinApiClient`, and `AudioPlayerHandler` are created and owned by
  the `AuthAuthenticated` state; access them only via `dioProvider`,
  `apiClientProvider`, `audioHandlerProvider` (each throws when not
  authenticated). Credentials persist in the platform keychain
  (`SecureStorageService`).
- `JellyfinAuthInterceptor` silently re-authenticates on 401/403 with the stored
  password and replays pending requests; on failure it clears the session.
- Core premise: `JellyfinItem.displayName` derives the filesystem basename from
  the item's `Path` (stripping the audio extension), NOT Jellyfin's metadata
  `Name`. Use `displayName` for all user-facing folder/track labels.
- Audio: `AudioPlayerHandler` sets a single `AudioSource` at a time and keeps the
  queue in memory, because giving just_audio hundreds of network sources hangs;
  `play()` is wrapped in a 15s timeout. Extend this design rather than building a
  `ConcatenatingAudioSource`.

## Android UI gotcha (hard-won)

Each list screen's `Scaffold` has `bottomNavigationBar: MiniPlayer`, which is a
zero-height `SizedBox.shrink()` when idle. Flutter's Scaffold then strips the
body's bottom padding, so the last row sits under the system nav bar and its tap
is swallowed. List screens must add explicit
`padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom + 8)`
(see `browse_screen.dart`, `directory_screen.dart`). `test/insets_test.dart`
guards this — keep it passing and copy the pattern on any new list screen.

## Conventions & constraints

- Don't guess or estimate; ask the user when in doubt.
- Never commit credentials or private URLs (keystore, `key.properties`, server
  URLs). Only placeholders and env-var reads go in code.
- Verify each finished feature with the user before committing and pushing.
- Performance/timing issues: reproduce on a real device. Ask the user to run it
  while you watch the logs — do not run device tests or screenshots yourself.
- Only Android is maintained; `ios/`, `web/`, `linux/`, `macos/`, `windows/` are
  default Flutter scaffolding.
- Commit message prefixes in history: `feat:`, `fix:`, `docs:`, `chore:`, `ci:`.
