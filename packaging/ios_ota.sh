#!/usr/bin/env bash
# Over-the-air (install from a link) files for the signed iOS build.
#
#   packaging/ios_ota.sh manifest <version> <ipa-url> [<icon-base-url>]
#     Prints a manifest.plist for itms-services:// installs. iOS fetches the manifest and the
#     IPA itself, both over HTTPS with a trusted certificate.
#   packaging/ios_ota.sh site <version> <site-url> <ipa> <android-apk-url or ''> <out-dir>
#     Builds the install page for GitHub Pages: index.html, manifest.plist, version.txt, the IPA and icons.
set -euo pipefail
cd "$(dirname "$0")/.."
BUNDLE_ID=tech.fenna.watchy
ICONS=ios/Runner/Assets.xcassets/AppIcon.appiconset

manifest() {
  local version=$1 ipa_url=$2 icons=${3:-}
  cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>items</key>
  <array>
    <dict>
      <key>assets</key>
      <array>
        <dict>
          <key>kind</key><string>software-package</string>
          <key>url</key><string>$ipa_url</string>
        </dict>
EOF
  if [ -n "$icons" ]; then
    cat <<EOF
        <dict>
          <key>kind</key><string>display-image</string>
          <key>url</key><string>$icons/icon-57.png</string>
        </dict>
        <dict>
          <key>kind</key><string>full-size-image</string>
          <key>url</key><string>$icons/icon-512.png</string>
        </dict>
EOF
  fi
  cat <<EOF
      </array>
      <key>metadata</key>
      <dict>
        <key>bundle-identifier</key><string>$BUNDLE_ID</string>
        <key>bundle-version</key><string>$version</string>
        <key>kind</key><string>software</string>
        <key>title</key><string>Watchy</string>
      </dict>
    </dict>
  </array>
</dict>
</plist>
EOF
}

site() {
  local version=$1 url=${2%/} ipa=$3 apk_url=$4 out=$5
  mkdir -p "$out"
  cp "$ipa" "$out/Watchy.ipa"
  # Same icon the app uses; sips ships with macOS, elsewhere keep the full-size PNG.
  if command -v sips >/dev/null; then
    sips -z 57 57 "$ICONS/Icon-App-1024x1024@1x.png" --out "$out/icon-57.png" >/dev/null
    sips -z 512 512 "$ICONS/Icon-App-1024x1024@1x.png" --out "$out/icon-512.png" >/dev/null
  else
    cp "$ICONS/Icon-App-1024x1024@1x.png" "$out/icon-57.png"
    cp "$ICONS/Icon-App-1024x1024@1x.png" "$out/icon-512.png"
  fi
  cp "$ICONS/Icon-App-60x60@3x.png" "$out/apple-touch-icon.png"
  manifest "$version" "$url/Watchy.ipa" "$url" > "$out/manifest.plist"
  # watchy-app's install-page.yml and this repo's release job read it to see which build is live.
  echo "$version" > "$out/version.txt"
  local install="itms-services://?action=download-manifest&amp;url=$url/manifest.plist"
  cat > "$out/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Install Watchy $version</title>
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<style>
  body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #0b1220; color: #e6edf7;
         font: 16px/1.5 -apple-system, system-ui, sans-serif; text-align: center; }
  main { padding: 32px 24px; max-width: 420px; }
  img { width: 96px; height: 96px; border-radius: 22px; }
  h1 { margin: 16px 0 4px; font-size: 28px; }
  a.button { display: block; margin: 16px 0; padding: 14px; border-radius: 12px; background: #4da3ff; color: #06101f;
             font-weight: 700; text-decoration: none; }
  a.button.secondary { background: #1c2a40; color: #e6edf7; }
  p.note { color: #9fb0c8; font-size: 14px; }
</style>
</head>
<body>
<main>
  <img src="icon-512.png" alt="">
  <h1>Watchy</h1>
  <div>Version $version</div>
  <a class="button" href="$install">Install on iPhone or iPad</a>
$([ -n "$apk_url" ] && echo "  <a class=\"button secondary\" href=\"$apk_url\">Download for Android (APK)</a>")
  <p class="note">iPhone: open this page in Safari. Only devices registered for Watchy can install it.
  After installing, the app appears on your Home Screen.<br>
$([ -n "$apk_url" ] && echo "  Android: open the APK and allow installs from your browser when asked.")</p>
</main>
</body>
</html>
EOF
}

cmd=${1:-}; shift || true
case "$cmd" in
  manifest) manifest "$@" ;;
  site) site "$@" ;;
  *) echo "usage: $0 manifest|site ..." >&2; exit 2 ;;
esac
