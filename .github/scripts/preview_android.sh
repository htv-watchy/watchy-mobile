#!/usr/bin/env bash
# Run by patch.yml inside the Android emulator: installs Shorebird release $RELEASE of $APP_ID
# with the staging track (shorebird preview), waits for the updater to download the newest
# staging patch, relaunches the app and checks that it boots that patch.
set -uo pipefail
PKG=tech.fenna.watchy
summary() { echo "$1" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

# bundletool needs a key to sign the preview APKs (the runner has no debug keystore). A throwaway
# key is fine: preview uninstalls any existing app first.
KS="$RUNNER_TEMP/preview.jks"
keytool -genkeypair -keystore "$KS" -storepass preview -keypass preview -alias preview \
  -keyalg RSA -keysize 2048 -validity 1 -dname "CN=Watchy preview" >/dev/null 2>&1

adb logcat -c
shorebird preview --app-id="$APP_ID" --release-version="$RELEASE" --platform=android \
  --track=staging --device-id=emulator-5554 \
  --ks="$KS" --ks-pass=pass:preview --ks-key-alias=preview > preview.log 2>&1 &
PREVIEW=$!

downloaded=""
for _ in $(seq 1 60); do   # up to 10 minutes: download, install, first launch, patch download
  downloaded=$(adb logcat -d | grep -oE 'Patch [0-9]+ successfully downloaded' | tail -1)
  [ -n "$downloaded" ] && break
  if ! kill -0 "$PREVIEW" 2>/dev/null && ! adb shell pidof "$PKG" >/dev/null 2>&1; then
    echo "shorebird preview exited and the app isn't running."; break
  fi
  sleep 10
done
kill "$PREVIEW" 2>/dev/null || true
if [ -z "$downloaded" ]; then
  summary "Preview: no staging patch was downloaded."
  tail -40 preview.log; adb logcat -d | grep -i shorebird | tail -40
  exit 1
fi
summary "Preview, first launch: $downloaded."

# Second cold start: the engine should load the patch.
adb logcat -c
adb shell am force-stop "$PKG"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
for _ in $(seq 1 18); do
  if adb logcat -d | grep -qE 'Shorebird updater: (active|patch) path'; then
    summary "Preview, second launch: the app booted the patch."
    adb logcat -d | grep -i shorebird | tail -10
    exit 0
  fi
  sleep 5
done
summary "Preview, second launch: the patch did not boot."
adb logcat -d | grep -iE 'shorebird|flutter' | tail -60
exit 1
