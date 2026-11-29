#!/usr/bin/env bash
# Sets up iOS distribution signing on a CI macOS runner from repository secrets:
#   IOS_DIST_CERT_P12_BASE64, IOS_DIST_CERT_PASSWORD   distribution certificate + private key (.p12)
#   IOS_PROVISIONING_PROFILE_BASE64                    Ad Hoc (or Enterprise) profile for tech.fenna.watchy
#   APPLE_TEAM_ID                                      must match the profile's team
# Creates a temporary keychain, installs the profile, writes ios/Flutter/Signing.xcconfig
# (manual signing for the Runner target only) and $RUNNER_TEMP/ExportOptions.plist.
# GitHub outputs: ready=true|false, keychain=<path>, method=ad-hoc|enterprise|development.
# Missing secrets are not an error (ready=false): the workflow then builds unsigned.
# Prints no secret values.
#   packaging/ios_signing.sh
set -euo pipefail
cd "$(dirname "$0")/.."
: "${RUNNER_TEMP:?}" "${GITHUB_OUTPUT:?}"
BUNDLE_ID=tech.fenna.watchy
out() { echo "$1=$2" >> "$GITHUB_OUTPUT"; }
fail() { echo "::error::$1"; exit 1; }

missing=()
for v in IOS_DIST_CERT_P12_BASE64 IOS_DIST_CERT_PASSWORD IOS_PROVISIONING_PROFILE_BASE64 APPLE_TEAM_ID; do
  [ -n "${!v:-}" ] || missing+=("$v")
done
if [ ${#missing[@]} -gt 0 ]; then
  echo "::warning::iOS signing secrets missing (${missing[*]}): building unsigned, no IPA in this release."
  out ready false
  exit 0
fi

# Keychain with the distribution identity.
KEYCHAIN="$RUNNER_TEMP/watchy-signing.keychain-db"
KC_PASS=$(openssl rand -hex 24)
echo "::add-mask::$KC_PASS"
security create-keychain -p "$KC_PASS" "$KEYCHAIN"
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$KC_PASS" "$KEYCHAIN"
P12="$RUNNER_TEMP/dist.p12"
printf '%s' "$IOS_DIST_CERT_P12_BASE64" | base64 --decode > "$P12"
security import "$P12" -k "$KEYCHAIN" -P "$IOS_DIST_CERT_PASSWORD" -f pkcs12 -A \
  -T /usr/bin/codesign -T /usr/bin/security >/dev/null \
  || fail "Could not import IOS_DIST_CERT_P12_BASE64. Check IOS_DIST_CERT_PASSWORD, and export the .p12 from Keychain Access (certificate and private key together)."
rm -f "$P12"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KC_PASS" "$KEYCHAIN" >/dev/null
# shellcheck disable=SC2046
security list-keychains -d user -s "$KEYCHAIN" $(security list-keychains -d user | sed 's/"//g')
out keychain "$KEYCHAIN"

IDENTITY=$(security find-identity -v -p codesigning "$KEYCHAIN" | awk '/Distribution/ {print $2; exit}')
[ -n "$IDENTITY" ] || IDENTITY=$(security find-identity -v -p codesigning "$KEYCHAIN" | awk '/\)/ {print $2; exit}')
[ -n "$IDENTITY" ] || fail "The .p12 holds no code signing identity (it needs the certificate and its private key)."

# Provisioning profile.
PROFILE="$RUNNER_TEMP/watchy.mobileprovision"
PLIST="$RUNNER_TEMP/watchy-profile.plist"
printf '%s' "$IOS_PROVISIONING_PROFILE_BASE64" | base64 --decode > "$PROFILE"
security cms -D -i "$PROFILE" > "$PLIST" 2>/dev/null || fail "IOS_PROVISIONING_PROFILE_BASE64 is not a provisioning profile."
pb() { /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST" 2>/dev/null; }
UUID=$(pb UUID)
NAME=$(pb Name)
TEAM=$(pb TeamIdentifier:0)
APPID=$(pb Entitlements:application-identifier)
[ "$TEAM" = "$APPLE_TEAM_ID" ] || fail "The provisioning profile belongs to a different team than APPLE_TEAM_ID."
[ "$APPID" = "$TEAM.$BUNDLE_ID" ] || fail "The provisioning profile is for '${APPID#*.}', not $BUNDLE_ID."
DEVICES=0
if [ "$(pb ProvisionsAllDevices)" = "true" ]; then
  METHOD=enterprise
elif pb ProvisionedDevices >/dev/null; then
  DEVICES=$(pb ProvisionedDevices | grep -c '^ ' || true)
  if [ "$(pb Entitlements:get-task-allow)" = "true" ]; then METHOD=development; else METHOD=ad-hoc; fi
else
  fail "This is an App Store profile. Install from a link needs an Ad Hoc profile (or an Enterprise one)."
fi
for dir in "$HOME/Library/MobileDevice/Provisioning Profiles" "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"; do
  mkdir -p "$dir" && cp "$PROFILE" "$dir/$UUID.mobileprovision"
done
rm -f "$PROFILE"

# Manual signing for the Runner target (included by ios/Flutter/Release.xcconfig; Pods are not affected).
cat > ios/Flutter/Signing.xcconfig <<EOF
CODE_SIGN_STYLE = Manual
DEVELOPMENT_TEAM = $TEAM
CODE_SIGN_IDENTITY = $IDENTITY
CODE_SIGN_IDENTITY[sdk=iphoneos*] = $IDENTITY
PROVISIONING_PROFILE_SPECIFIER = $UUID
OTHER_CODE_SIGN_FLAGS = --keychain $KEYCHAIN
EOF

cat > "$RUNNER_TEMP/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>$METHOD</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>$IDENTITY</string>
  <key>provisioningProfiles</key>
  <dict><key>$BUNDLE_ID</key><string>$UUID</string></dict>
  <key>compileBitcode</key><false/>
  <key>stripSwiftSymbols</key><true/>
  <key>thinning</key><string>&lt;none&gt;</string>
  <!-- Keep CI's --build-name/--build-number: Shorebird matches patches to that exact version. -->
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
EOF

{
  echo "### iOS signing"
  echo "- Export method: \`$METHOD\`"
  echo "- Profile: $NAME (expires $(pb ExpirationDate))"
  [ "$METHOD" = enterprise ] || echo "- Registered devices: $DEVICES (only these can install the IPA)"
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
out method "$METHOD"
out ready true
