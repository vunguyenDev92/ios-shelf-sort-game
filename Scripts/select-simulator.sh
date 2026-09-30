#!/bin/sh
set -eu

if ! command -v xcrun >/dev/null 2>&1; then
    printf '%s\n' "error: xcrun is required to select an iOS Simulator." >&2
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    printf '%s\n' "error: python3 is required to select an iOS Simulator." >&2
    exit 1
fi

xcrun simctl list devices available --json | python3 -c '
import json
import os
import re
import sys

requested_udid = os.environ.get("SIMULATOR_UDID")
requested_name = os.environ.get("SIMULATOR_NAME")
try:
    payload = json.load(sys.stdin)
except (json.JSONDecodeError, OSError) as error:
    print(f"error: unable to read available simulators: {error}", file=sys.stderr)
    raise SystemExit(1)

candidates = []
for runtime, devices in payload.get("devices", {}).items():
    if ".SimRuntime.iOS-" not in runtime:
        continue

    version_match = re.search(r"iOS-(\d+)(?:-(\d+))?(?:-(\d+))?$", runtime)
    version = tuple(int(part or 0) for part in version_match.groups()) if version_match else (0, 0, 0)
    for device in devices:
        if not device.get("isAvailable", False):
            continue
        candidates.append({
            "name": device.get("name", ""),
            "udid": device.get("udid", ""),
            "state": device.get("state", ""),
            "version": version,
        })

if requested_udid:
    matches = [device for device in candidates if device["udid"] == requested_udid]
    missing_message = f"requested simulator UDID is unavailable: {requested_udid}"
elif requested_name:
    matches = [device for device in candidates if device["name"] == requested_name]
    missing_message = f"requested simulator is unavailable: {requested_name}"
else:
    matches = candidates
    missing_message = "no available iOS Simulator was found"

if not matches:
    print(f"error: {missing_message}", file=sys.stderr)
    print("Set SIMULATOR_UDID or SIMULATOR_NAME to an available simulator.", file=sys.stderr)
    raise SystemExit(1)

matches.sort(
    key=lambda device: (
        device["state"] == "Booted",
        device["version"],
        device["name"].startswith("iPhone"),
        device["name"],
    ),
    reverse=True,
)
print(matches[0]["udid"])
'
