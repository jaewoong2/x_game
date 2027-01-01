#!/bin/sh
# Build the PhotoKit extension in an isolated export project. Keep team IDs out of source control.
set -eu
cd "$(dirname "$0")/.."
engine=${GODOT_BIN:-"$PWD/godot/build/tools/Godot.app/Contents/MacOS/Godot"}
if [ ! -x "$engine" ]; then engine=/Applications/Godot.app/Contents/MacOS/Godot; fi
: "${IOS_TEAM_ID:?Set IOS_TEAM_ID to the Apple development team ID}"
case "$IOS_TEAM_ID" in *[!A-Za-z0-9]*) echo 'Invalid IOS_TEAM_ID' >&2; exit 2 ;; esac
case "${1:-debug}" in
  debug|release) mode=${1:-debug} ;;
  *) echo 'Usage: scripts/export-ios.sh [debug|release]' >&2; exit 2 ;;
esac
mkdir -p godot/build
out=$(mktemp -d "$PWD/godot/build/ios-XXXXXX")
project=$(mktemp -d "${TMPDIR:-/tmp}/telebeat-ios.XXXXXX")
trap 'rm -rf "$project"' EXIT
rsync -a --exclude=/build --exclude=/.godot godot/ "$project/"
sed -i '' "/^\[preset.1.options\]/a\\
application/app_store_team_id=\"$IOS_TEAM_ID\"
" "$project/export_presets.cfg"
./scripts/ios/build-photos.sh "$project"
"$engine" --headless --path "$project" --import
"$engine" --headless --path "$project" --script "$PWD/scripts/ios/check-photos.gd"
"$engine" --headless --path "$project" "--export-$mode" iOS "$out/Hanip.ipa"
plist="$out/Hanip/Hanip-Info.plist"
./scripts/clean-ios-usage.sh "$plist"
# 언어별 앱 이름과 사진 저장 권한 문구
python3 scripts/locale_files.py ios "$out" Hanip
plutil -extract NSPhotoLibraryAddUsageDescription raw -o - "$plist"
grep -q telebeat_photos_init "$out/Hanip/dummy.cpp"
echo "$out/Hanip.xcodeproj"
