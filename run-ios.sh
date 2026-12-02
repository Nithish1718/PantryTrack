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

mkdir -p "$project_dir/.build"
api_url="${LARDER_API_URL:-http://localhost:8765}"
backend_pid=""
cleanup() {
    if [[ -n "$backend_pid" ]]; then
        kill "$backend_pid" 2>/dev/null || true
        wait "$backend_pid" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

local_health() {
    curl --noproxy localhost --silent --fail --max-time 2 http://localhost:8765/health |
        python3 -c 'import json, sys; sys.exit(json.load(sys.stdin).get("service") != "larder")' 2>/dev/null
}

if [[ "$api_url" == "http://localhost:8765" ]] && ! local_health; then
    "$project_dir/run-server.sh" --host 127.0.0.1 --port 8765 >"$project_dir/.build/server.log" 2>&1 &
    backend_pid=$!
    for attempt in {1..30}; do
        local_health && break
        kill -0 "$backend_pid" 2>/dev/null || break
        sleep 0.25
    done
    if ! local_health; then
        cat "$project_dir/.build/server.log" >&2
        echo "Larder could not start its server on port 8765." >&2
        exit 1
    fi
fi

echo "Booting the iPhone simulator…"
open -a "$(xcode-select -p)/Applications/Simulator.app"
xcrun simctl bootstatus "$device" -b

echo "Building Larder…"
build_dir="$project_dir/.build/xcode"
xcodebuild -project "$project_dir/Larder.xcodeproj" -scheme Larder -configuration Debug \
    -sdk iphonesimulator -destination "id=$device" -derivedDataPath "$build_dir" \
    "LARDER_API_URL=$api_url" build

xcrun simctl install "$device" "$build_dir/Build/Products/Debug-iphonesimulator/Larder.app"
xcrun simctl launch --terminate-running-process "$device" org.larder.pantry
if [[ -n "$backend_pid" ]]; then
    echo "Larder is running. Keep this terminal open for the local server. Press Control-C to stop it."
    wait "$backend_pid"
fi
