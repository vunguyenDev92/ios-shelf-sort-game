#!/bin/sh
set -eu

script_directory="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
repository_root="$(dirname "$script_directory")"
project="${repository_root}/ShelfSort.xcodeproj"
scheme="${SCHEME:-ShelfSort-Development}"
artifact_root="${ARTIFACT_ROOT:-${repository_root}/build}"
derived_data="${DERIVED_DATA_PATH:-${artifact_root}/DerivedData}"
source_packages="${SOURCE_PACKAGES_PATH:-${artifact_root}/SourcePackages}"
package_cache="${PACKAGE_CACHE_PATH:-${artifact_root}/PackageCache}"

"${script_directory}/generate.sh"
xcodebuild \
    -resolvePackageDependencies \
    -project "$project" \
    -scheme "$scheme" \
    -derivedDataPath "$derived_data" \
    -clonedSourcePackagesDirPath "$source_packages" \
    -packageCachePath "$package_cache"

simulator_id="$("${script_directory}/select-simulator.sh")"

xcodebuild \
    -project "$project" \
    -scheme "$scheme" \
    -destination "platform=iOS Simulator,id=${simulator_id}" \
    -derivedDataPath "$derived_data" \
    -clonedSourcePackagesDirPath "$source_packages" \
    -packageCachePath "$package_cache" \
    -skipPackageUpdates \
    CODE_SIGNING_ALLOWED=NO \
    test

xcodebuild \
    -project "$project" \
    -scheme "$scheme" \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$derived_data" \
    -clonedSourcePackagesDirPath "$source_packages" \
    -packageCachePath "$package_cache" \
    -skipPackageUpdates \
    CODE_SIGNING_ALLOWED=NO \
    build
