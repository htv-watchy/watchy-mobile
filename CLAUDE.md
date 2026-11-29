# CLAUDE.md: watchy-mobile

Small repo, no agent roster: the session works directly.

- **What:** the Watchy phone/tablet app shell. The Dart code is the `watchy_core` package from
  `../watchy/core` (git dependency on htv-watchy/watchy `main`, `path: core`, pinned in `pubspec.lock`). This repo owns `android/`,
  `ios/`, `packaging/` (iOS signing, install page), `defines.json` and the phone release
  (`.github/workflows/mobile.yml`). See README.md.
- **Screens, player, sign-in, updater logic:** change them in watchy `core/`, not here (FOLLOW-UP
  watchy). Then `flutter pub upgrade watchy_core` here, or let the release do it. A core change to
  assets, fonts, the `flutter:` section or a plugin needs a full release here, not a Shorebird patch
  (core CI labels it `needs-phone-release`). Releases before 2.9.0 were built from `watchy_mac`
  and can't be patched from core (`patch.yml` refuses).
- **Checks:** `flutter pub get && flutter analyze --no-fatal-infos && flutter test --dart-define-from-file=defines.json`.
  Every build and run takes `--dart-define-from-file=defines.json`.
- **Non-negotiables:** app id `tech.fenna.watchy` and the signing key never change (installed
  phones must keep updating); release asset names (`-android.apk`, `-ios.ipa`,
  `-install-page.zip`, `manifest.plist`) never change; versions only go up (continuing from 2.6.0;
  build numbers are run number + 100); the install page URL stays
  https://htv-watchy.github.io/watchy-app/; never commit signing material; never build in a
  stream key or log the secret.
- **Git:** branch per change, PR to `main`, Conventional Commits (`<type>(<scope>): …`, scopes
  `android`, `ios`, `ci`, `deps`, `release`).
