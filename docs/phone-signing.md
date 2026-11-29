# Signed phone builds (Android APK, iOS install from a link)

A manual run of **Actions → Desktop apps → Run workflow** builds signed phone apps when these
repository secrets exist (Settings → Secrets and variables → Actions → New repository secret).
Without them the release is desktop-only, as before. Never commit any of these files.

## Android (4 secrets)

Create an upload/release key once and keep a backup: every future APK must be signed with the
same key, or installed apps can't update.

```sh
keytool -genkeypair -v -keystore watchy-release.jks -alias watchy \
  -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Watchy"
base64 -i watchy-release.jks | pbcopy        # macOS: copies the value for the secret
keytool -list -v -keystore watchy-release.jks -alias watchy | grep SHA256   # fingerprint
```

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the base64 of `watchy-release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
| `ANDROID_KEY_ALIAS` | `watchy` (the `-alias` above) |
| `ANDROID_KEY_PASSWORD` | the key password (the same as the keystore password unless you set another) |

The run's summary shows the certificate SHA-256 that `assetlinks.json` and the key service
(`ANDROID_CERT_SHA256`) need.

## iOS (4 secrets, Apple Developer Program account)

Install from a link needs an **Ad Hoc** profile (only the iPhones/iPads registered in it can
install) or an **Enterprise** profile. An App Store profile does not work.

1. **Devices:** developer.apple.com → Certificates, IDs & Profiles → Devices → add each
   iPhone/iPad by UDID (Finder shows it when you click the serial number of a connected phone).
2. **App ID:** Identifiers → `+` → App IDs → App → bundle ID `tech.fenna.watchy` (explicit).
   Turn on **Associated Domains** here (sign-in v2 uses `webcredentials:watchy.zuxi.me`, and
   `webcredentials:key.zuxi.me` for passkeys made before the move, for Face ID passkeys;
   `ios/Runner/Runner.entitlements`) and regenerate the profile, or the signed IPA build
   fails. The key service needs `APPLE_APP_IDS=<TEAMID>.tech.fenna.watchy` so both hosts list the app.
3. **Certificate:** Certificates → `+` → **Apple Distribution**, upload a CSR from Keychain
   Access (Certificate Assistant → Request a Certificate From a Certificate Authority), download
   and open it. In Keychain Access → My Certificates, right-click "Apple Distribution: …" →
   Export → `.p12` with a password. Export from Keychain Access: a `.p12` made with OpenSSL 3
   defaults may not import on the macOS runner.
4. **Profile:** Profiles → `+` → **Ad Hoc** → App ID `tech.fenna.watchy` → the certificate → the
   devices → download `.mobileprovision`. Adding a device later means regenerating the profile,
   updating the secret and running a new release.

```sh
base64 -i Watchy-dist.p12 | pbcopy
base64 -i Watchy_AdHoc.mobileprovision | pbcopy
```

| Secret | Value |
|---|---|
| `IOS_DIST_CERT_P12_BASE64` | the base64 of the `.p12` |
| `IOS_DIST_CERT_PASSWORD` | the `.p12` export password |
| `IOS_PROVISIONING_PROFILE_BASE64` | the base64 of the `.mobileprovision` |
| `APPLE_TEAM_ID` | the 10-character Team ID (Membership details); also used for macOS notarization |

## Install page (once)

Settings → Pages → Build and deployment → Source: **GitHub Actions**. Each release then deploys
`https://htv-watchy.github.io/watchy-app/` with an "Install on iPhone" button (an
`itms-services://` link to `manifest.plist`, served next to a copy of the IPA) and the Android
APK link. Open it in Safari on a registered iPhone. The release itself also carries
`Watchy-<v>-ios.ipa` and a `manifest.plist` that points at that release asset.

## TV sign-in links (watchy.zuxi.me/link)

Scanning a TV's QR code opens `https://watchy.zuxi.me/link?code=…` (older TV builds:
`https://key.zuxi.me/link?code=…`) in the phone app (iOS universal
link, Android verified app link) for the approve screen. Without these values the link opens
the web `/link` page instead, which still works. The key backend serves the two `/.well-known/`
files on both hosts from its env:

- `APPLE_APP_IDS=<TEAMID>.tech.fenna.watchy` (the App ID needs the Associated Domains
  capability, already needed for passkeys);
- `ANDROID_PACKAGE=tech.fenna.watchy` and `ANDROID_CERT_SHA256=<release cert SHA-256>`
  (`keytool -list -v -keystore <release keystore>`).

App side: `applinks:watchy.zuxi.me` and `applinks:key.zuxi.me` in
`mac/ios/Runner/Runner.entitlements` and the `autoVerify` intent filter for `/link` on both hosts
in `mac/android/app/src/main/AndroidManifest.xml`. Drop key.zuxi.me from both once it is retired
(POO-72).

## Where things come from

- Workflow: `.github/workflows/app.yml` (jobs `android`, `ios`, `release`, `install-page`, `install-page-deploy`).
- iOS signing setup: `mac/packaging/ios_signing.sh` (temporary keychain, manual signing for the
  Runner target through `mac/ios/Flutter/Signing.xcconfig`, export options).
- Manifest and page: `mac/packaging/ios_ota.sh`.
- Android signing: `mac/android/app/build.gradle.kts` reads `ANDROID_KEYSTORE_PATH`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` from the environment.
