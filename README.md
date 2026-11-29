# watchy-mobile

Watchy for iPhone, iPad and Android phones and tablets. Part of
[Watchy](https://github.com/htv-watchy/watchy).

**Install:** open https://htv-watchy.github.io/watchy-app/ on the phone (iPhone: in Safari,
registered devices only). Installed apps offer updates on launch.

## How it is built

The app itself (every screen, the player, sign-in, the updater) is the Flutter package
`watchy_mac` in [watchy-app](https://github.com/htv-watchy/watchy-app) (`mac/`), shared with the
desktop apps. This repo is the phone app around it:

| Path | What |
|---|---|
| `lib/main.dart` | Calls `watchy_mac`'s `main()` |
| `pubspec.yaml` / `pubspec.lock` | `watchy_mac` as a git dependency (`ref: main`); the lock pins the commit |
| `defines.json` | Build defines: fonts and art under `packages/watchy_mac/`, updates from this repo's releases |
| `android/`, `ios/` | The runners (moved from watchy-app with their history): app id `tech.fenna.watchy` |
| `packaging/` | iOS signing on CI, the install page and `manifest.plist` |
| `docs/phone-signing.md` | Signing secrets, the install page, TV sign-in links |
| `.github/workflows/mobile.yml` | PR builds and the phone release |

So a change to a screen is a watchy-app PR (its CI builds this app against the branch); it
reaches phones with the next release here. A change to `AndroidManifest.xml`, `Info.plist`,
entitlements, signing or the release is a PR here.

## Develop

Every build needs `--dart-define-from-file=defines.json`, or fonts and art are missing:

```bash
flutter pub get
flutter run --dart-define-from-file=defines.json
flutter test --dart-define-from-file=defines.json
```

To work against a local watchy-app checkout, create `pubspec_overrides.yaml` (gitignored):

```yaml
dependency_overrides:
  watchy_mac:
    path: ../watchy-app/mac
```

To move the pinned watchy-app commit without releasing: `flutter pub upgrade watchy_mac`, then a PR.

## Release

Actions tab, then **Phone apps**, then Run workflow with a version newer than the latest release
(phone versions continue from 2.6.0, the last one released from watchy-app). It builds the
newest watchy-app main by default and publishes:

- `Watchy-<v>-android.apk`: signed with the same key as before, so installed phones update;
- `Watchy-<v>-ios.ipa`, `manifest.plist` and `Watchy-<v>-install-page.zip` (Ad Hoc);
- the Play bundle `Watchy-<v>-android.aab` (`STORE_BUILD=true`, no in-app updater) as a
  workflow artifact only.

These asset names are a contract with the updater and the install page: never rename them.
The release stays a prerelease until watchy-app's install page serves the new build, then it
becomes latest (details in `docs/phone-signing.md`).
