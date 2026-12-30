#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jyothi-preview.XXXXXX")"
mkdir -p previews
device="$(xcrun simctl list devices available --json | python3 -c '
import json, sys, re
data=json.load(sys.stdin)["devices"]
candidates=[]
for runtime, devices in data.items():
    if ".iOS-" not in runtime: continue
    version=tuple(int(n) for n in re.findall("[0-9]+",runtime.split(".iOS-")[-1]))
    for d in devices:
        if d["name"].startswith("iPhone") and version >= (17,):
            candidates.append((version, d["name"] in ["iPhone 17","iPhone 16 Pro","iPhone 16"], d["udid"]))
if not candidates: sys.exit("No installed iPhone simulator. The IPA is already saved.")
print(max(candidates)[2])')"
xcrun simctl bootstatus "$device" -b
trap 'xcrun simctl shutdown "$device" || true' EXIT
xcodebuild -project Jyothi.xcodeproj -scheme Jyothi -configuration Debug \
   -sdk iphonesimulator -destination "platform=iOS Simulator,id=$device" \
   -derivedDataPath "$dir/Derived" CODE_SIGNING_ALLOWED=NO build
xcrun simctl install "$device" "$dir/Derived/Build/Products/Debug-iphonesimulator/Jyothi.app"
bundle=app.jyothi.adb.timetable
for tab in 0 1 2; do
    case "$tab" in 0) view=Today ;; 1) view=Week ;; 2) view=Ask ;; esac
    xcrun simctl launch --terminate-running-process "$device" "$bundle" -PreviewTab "$tab"
    sleep 5
    xcrun simctl io "$device" screenshot "previews/$view.png"
    xcrun simctl terminate "$device" "$bundle"
done
