#!/bin/sh
set -eu

minimum_xcodegen_version="2.42.0"

if ! command -v xcodebuild >/dev/null 2>&1; then
    printf '%s\n' "error: Xcode command-line tools are required." >&2
    exit 1
fi

if ! command -v xcodegen >/dev/null 2>&1; then
    cat >&2 <<EOF
error: XcodeGen is required but is not installed.
Install XcodeGen using your approved tooling, then rerun this command.
Homebrew example (not run automatically): brew install xcodegen
Required version: ${minimum_xcodegen_version} or newer.
EOF
    exit 1
fi

version="$(xcodegen version | awk '{print $NF}')"
printf '%s\n' "XcodeGen ${version} found."
printf '%s\n' "Run 'make generate' to create ShelfSort.xcodeproj."
