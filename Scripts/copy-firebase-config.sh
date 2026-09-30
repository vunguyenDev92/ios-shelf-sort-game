#!/bin/sh
set -eu

configuration_name="${CONFIGURATION:-Development}"
source_file="${SRCROOT}/Configuration/Firebase/GoogleService-Info-${configuration_name}.plist"
destination_file="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/GoogleService-Info.plist"

if [ -f "$source_file" ]; then
    mkdir -p "$(dirname "$destination_file")"
    cp "$source_file" "$destination_file"
    printf '%s\n' "Copied local Firebase configuration for ${configuration_name}."
    exit 0
fi

if [ "${FIREBASE_ENABLED:-NO}" = "YES" ] && [ "$configuration_name" = "Production" ]; then
    printf '%s\n' "error: Firebase is enabled for Production, but ${source_file} is missing." >&2
    exit 1
fi

printf '%s\n' "Firebase configuration not present; Firebase remains unavailable for ${configuration_name}."
