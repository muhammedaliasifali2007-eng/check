#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-unsigned}"
case "$mode" in
    unsigned|signed) ;;
    *) echo "Usage: bash Scripts/build.sh [signed|unsigned]" >&2; exit 2 ;;
esac
root="$(pwd)"
work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jyothi.XXXXXX")"
keychain="$work/Signing.keychain-db"
installed=""
cleanup() {
    if [[ -e "$keychain" ]]; then security delete-keychain "$keychain" >/dev/null 2>&1 || true; fi
    if [[ -n "$installed" ]]; then rm -f "$installed"; fi
    rm -f "$work/identity.p12" "$work/profile.mobileprovision" "$work/profile.plist"
}
trap cleanup EXIT

if [[ "$mode" == signed ]]; then
    : "${IOS_P12_BASE64:?Set the IOS_P12_BASE64 repository secret}"
    : "${IOS_P12_PASSWORD:?Set the IOS_P12_PASSWORD repository secret}"
    : "${IOS_PROFILE_BASE64:?Set the IOS_PROFILE_BASE64 repository secret}"
    umask 077
    printf '%s' "$IOS_P12_BASE64" | base64 -D > "$work/identity.p12"
    printf '%s' "$IOS_PROFILE_BASE64" | base64 -D > "$work/profile.mobileprovision"
    unset IOS_P12_BASE64 IOS_PROFILE_BASE64
    security cms -D -i "$work/profile.mobileprovision" > "$work/profile.plist"
    python3 - "$work/profile.plist" <<'PY'
import datetime, plistlib, sys
with open(sys.argv[1], 'rb') as f:
    profile = plistlib.load(f)
identifier = profile["Entitlements"]["application-identifier"].split(".", 1)[1]
if "*" in identifier or not profile.get("ProvisionedDevices"):
    sys.exit("Supply an explicit App ID and a device-based Development or Ad Hoc profile.")
if profile["ExpirationDate"] <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None):
    sys.exit("The supplied Apple profile has expired.")
PY
    plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$work/profile.plist"; }
    uuid="$(plist UUID)"
    team="$(plist TeamIdentifier:0)"
    app_id="$(plist Entitlements:application-identifier)"
    bundle="${app_id#*.}"
    identity="Apple Distribution"
    if [[ "$(plist Entitlements:get-task-allow)" == true ]]; then identity="Apple Development"; fi
    password="$(openssl rand -hex 24)"
    security create-keychain -p "$password" "$keychain"
    security unlock-keychain -p "$password" "$keychain"
    security set-keychain-settings -lut 3600 "$keychain"
    security import "$work/identity.p12" -k "$keychain" -P "$IOS_P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
    unset IOS_P12_PASSWORD
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" >/dev/null
    security list-keychains -d user -s "$keychain"
    profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
    mkdir -p "$profiles"
    cp "$work/profile.mobileprovision" "$profiles/$uuid.mobileprovision"
    installed="$profiles/$uuid.mobileprovision"
    umask 022
    sign=(CODE_SIGN_STYLE=Manual "DEVELOPMENT_TEAM=$team" "PRODUCT_BUNDLE_IDENTIFIER=$bundle"
          "CODE_SIGN_IDENTITY=$identity" "PROVISIONING_PROFILE_SPECIFIER=$uuid")
else
    sign=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO "CODE_SIGN_IDENTITY=")
fi

xcodebuild -project Jyothi.xcodeproj -scheme Jyothi -configuration Release \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$work/Derived" \
    "CURRENT_PROJECT_VERSION=${GITHUB_RUN_NUMBER:-1}" "${sign[@]}" clean build
app="$work/Derived/Build/Products/Release-iphoneos/Jyothi.app"
test -x "$app/Jyothi"
test -s "$app/Timetable.json"
test -s "$app/Assets.car"
plutil -lint "$app/Info.plist"
xcrun lipo "$app/Jyothi" -verify_arch arm64
if [[ "$mode" == signed ]]; then
    test -s "$app/embedded.mobileprovision"
    codesign --verify --deep --strict --verbose=2 "$app"
fi
mkdir -p "$work/package/Payload" "$root/dist"
ditto "$app" "$work/package/Payload/Jyothi.app"
ipa="$root/dist/Jyothi-$mode.ipa"
(cd "$work/package" && /usr/bin/zip -qry "$work/Jyothi.ipa" Payload)
unzip -tq "$work/Jyothi.ipa"
cp "$work/Jyothi.ipa" "$ipa"
echo "Built $ipa"
