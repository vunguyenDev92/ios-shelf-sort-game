#!/bin/sh
set -eu

script_directory="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
repository_root="$(dirname "$script_directory")"

"${script_directory}/bootstrap.sh"
cd "$repository_root"
xcodegen generate --spec project.yml
python3 Scripts/update-test-plan.py

workspace_settings_directory="ShelfSort.xcodeproj/project.xcworkspace/xcshareddata"
mkdir -p "$workspace_settings_directory"
cat > "${workspace_settings_directory}/WorkspaceSettings.xcsettings" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>DerivedDataCustomLocation</key>
    <string>../../../build/DerivedData</string>
    <key>DerivedDataLocationStyle</key>
    <string>WorkspaceRelativePath</string>
</dict>
</plist>
EOF

printf '%s\n' "Generated ShelfSort.xcodeproj from project.yml."
printf '%s\n' "Configured Xcode workspace DerivedData under build/DerivedData."
