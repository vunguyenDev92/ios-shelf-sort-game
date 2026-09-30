#!/bin/sh
set -eu

script_directory="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
repository_root="$(dirname "$script_directory")"
project="${repository_root}/BaseApp.xcodeproj"
scheme="${SCHEME:-BaseApp-Development}"
derived_data="${DERIVED_DATA_PATH:-${repository_root}/build/DerivedData}"

"${script_directory}/generate.sh"
simulator_id="$("${script_directory}/select-simulator.sh")"

xcodebuild \
    -project "$project" \
    -scheme "$scheme" \
    -destination "platform=iOS Simulator,id=${simulator_id}" \
    -derivedDataPath "$derived_data" \
    CODE_SIGNING_ALLOWED=NO \
    test

xcodebuild \
    -project "$project" \
    -scheme "$scheme" \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$derived_data" \
    CODE_SIGNING_ALLOWED=NO \
    build
