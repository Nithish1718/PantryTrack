#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ "$(uname -s)" != Darwin ]]; then
    echo "The iPhone simulator requires a Mac with Xcode 16 or newer." >&2
    exit 1
fi
if ! xcrun --find simctl >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
    echo "Install or open Xcode 16 or newer and complete its initial setup." >&2
    echo "Select its Command Line Tools in Xcode → Settings → Locations." >&2
    exit 1
fi
if ! command -v python3 >/dev/null || ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))'; then
    echo "Install Python 3.9 or newer before running this launcher." >&2
    exit 1
fi

if [[ ! -f "$project_dir/iOS/Firebase/GoogleService-Info.plist" ]]; then
    echo "Put GoogleService-Info.plist in iOS/Firebase before running Larder." >&2
    exit 1
fi

device="$(
    xcrun simctl list --json devices available | python3 -c '
import json
import os
import re
import sys

preferred = os.environ.get("LARDER_SIMULATOR")
candidates = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    match = re.search(r"\.iOS-(\d+)(?:-(\d+))?(?:-(\d+))?$", runtime)
    if not match:
        continue
    version = tuple(int(part or 0) for part in match.groups())
    if version < (17, 0, 0):
        continue
    for device in devices:
        if not device["name"].startswith("iPhone") or not device.get("isAvailable", True):
            continue
        if preferred and preferred not in (device["name"], device["udid"]):
            continue
        candidates.append((device["state"] == "Booted", version, device["name"], device["udid"]))

if not candidates:
    print("No matching iPhone simulator with iOS 17 or later. Install one in Xcode → Settings → Components.", file=sys.stderr)
    sys.exit(1)
print(max(candidates)[-1])
'
)"

echo "Booting the iPhone simulator…"
open -a "$(xcode-select -p)/Applications/Simulator.app"
xcrun simctl bootstatus "$device" -b

echo "Building Larder…"
build_dir="$project_dir/.build/xcode"
xcodebuild -project "$project_dir/Larder.xcodeproj" -scheme Larder -configuration Debug \
    -sdk iphonesimulator -destination "id=$device" -derivedDataPath "$build_dir" build

xcrun simctl install "$device" "$build_dir/Build/Products/Debug-iphonesimulator/Larder.app"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$build_dir/Build/Products/Debug-iphonesimulator/Larder.app/Info.plist")"
xcrun simctl launch --terminate-running-process "$device" "$bundle_id"
