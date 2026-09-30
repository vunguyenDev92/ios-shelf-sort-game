#!/bin/sh
set -eu

script_directory="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
repository_root="$(dirname "$script_directory")"

"${script_directory}/bootstrap.sh"
cd "$repository_root"
xcodegen generate --spec project.yml
python3 Scripts/update-test-plan.py
printf '%s\n' "Generated BaseApp.xcodeproj from project.yml."
