# Watchy for phones and tablets

Watch live NHL games on iPhone, iPad and Android phones and tablets. Pick a game, choose a
broadcast, or browse what's on in a TV-style guide, and control Watchy on your TV from your phone.
Part of [Watchy](https://github.com/htv-watchy) · Docs: **[htv.zuxi.me](https://htv.zuxi.me)**

<p align="center">
  <img src="https://github.com/htv-watchy/watchy/raw/main/core/test/goldens/home_phone.png" alt="Watchy on a phone: the Home screen with a live game" width="300">
</p>

## Install

Open **https://htv-watchy.github.io/watchy-app/** on the phone.

- **iPhone and iPad:** open it in Safari and tap Install. This is an Ad Hoc build, so the device
  has to be registered first.
- **Android:** tap the APK link and allow your browser to install apps when Android asks.

The same files are on the [latest release](https://github.com/htv-watchy/watchy-mobile/releases/latest).
Installed apps offer updates on launch. You sign in with a Watchy account; ask the person who
gave you Watchy for one. More help: [Phones](https://htv.zuxi.me/downloads/mobile/) and
[Troubleshooting](https://htv.zuxi.me/watch/troubleshooting/) in the docs.

## How it is built

The app itself (every screen, the player, sign-in, the updater) is the Flutter package
`watchy_core` in [watchy](https://github.com/htv-watchy/watchy) (`core/`), shared with the
desktop apps. This repo is the phone app around it:

| Path | What |
|---|---|
| `lib/main.dart` | Calls `watchy_core`'s `main()` |
| `pubspec.yaml` / `pubspec.lock` | `watchy_core` as a git dependency (htv-watchy/watchy `core/`, `ref: main`); the lock pins the commit |
| `defines.json` | Build defines: fonts and art under `packages/watchy_core/`, updates from this repo's releases |
| `android/`, `ios/` | The runners (moved from watchy-app with their history): app id `tech.fenna.watchy` |
| `packaging/` | iOS signing on CI, the install page and `manifest.plist` |
| `docs/phone-signing.md` | Signing secrets, the install page, TV sign-in links |
| `.github/workflows/mobile.yml` | PR builds and the phone release |

So a change to a screen is a watchy `core/` PR (its CI builds this app against the branch, or
against a branch here with the same name); it
reaches phones with the next release here. A change to `AndroidManifest.xml`, `Info.plist`,
entitlements, signing or the release is a PR here.

## Develop

Every build needs `--dart-define-from-file=defines.json`, or fonts and art are missing:

```bash
flutter pub get
flutter run --dart-define-from-file=defines.json
flutter test --dart-define-from-file=defines.json
```

To work against a local watchy checkout, create `pubspec_overrides.yaml` (gitignored):

```yaml
dependency_overrides:
  watchy_core:
    path: ../watchy/core
```

Keep the `flutter_web_auth_2_desktop_webview` override from `pubspec.yaml` in that file too:
`pubspec_overrides.yaml` replaces the pubspec's overrides.

To move the pinned core commit without releasing: `flutter pub upgrade watchy_core`, then a PR.

## Release

Actions tab, then **Phone apps**, then Run workflow with a version newer than the latest release
(phone versions continue from 2.6.0, the last one released from watchy-app). It builds the
newest watchy main (`core/`) by default and publishes:

- `Watchy-<v>-android.apk`: signed with the same key as before, so installed phones update;
- `Watchy-<v>-ios.ipa`, `manifest.plist` and `Watchy-<v>-install-page.zip` (Ad Hoc);
- the Play bundle `Watchy-<v>-android.aab` (`STORE_BUILD=true`, no in-app updater) as a
  workflow artifact only.

These asset names are a contract with the updater and the install page: never rename them.
The release stays a prerelease until watchy-app's install page serves the new build, then it
becomes latest (details in `docs/phone-signing.md`).

The APK and IPA are built with `shorebird release` (Shorebird release `<v>+<build>`), so they
can take code push patches. The Play bundle stays a plain Flutter build. A release needs the
`SHOREBIRD_TOKEN` secret (a Shorebird service account key, Developer role).

## Code push patches (Shorebird)

Dart-only fixes, meaning a change in watchy's `core/lib` with no new plugin, native, asset or
Flutter change, can reach installed phones without a new release. Run **Actions → Phone
patch**:

1. `patch` (release `latest`): builds the newest watchy main (`core/`) against that release and
   publishes it to the **staging** track. On Android it then installs the release on an emulator
   with `shorebird preview --track staging` and checks that the patch downloads and boots.
   iOS patches have to run at least 95% natively (`--min-link-percentage=95`). They build with
   the same Xcode and CocoaPods versions as the release, which the release notes record.
2. `promote` with the patch number: moves the patch to **stable**. Phones download it on their
   next launch and run it the launch after. Settings → APP shows "Watchy <v> · patch <n>", and
   "Restart to update" while a downloaded patch is waiting.
3. `rollback` (and `rollforward`) with the patch number, if a patch misbehaves.

Only releases from 2.9.0 on (built from `watchy_core`, `pkg=watchy_core` in their notes) can take
patches; `patch` refuses older ones. If the patch stops with native or asset changes (exit 70),
ship a release with **Phone apps** instead. The installed app then updates through the in-app updater, as before.
