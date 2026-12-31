#!/bin/sh
# Godot가 내보낸 Xcode 프로젝트에서 비어 있는 미사용 설명만 제거한다.
set -eu
plist=${1:?내보낸 프로젝트의 Info.plist 경로를 지정하세요}
plutil -lint "$plist"
for key in NSCameraUsageDescription NSPhotoLibraryUsageDescription NSMicrophoneUsageDescription; do
  if value=$(plutil -extract "$key" raw -expect string -o - "$plist" 2>/dev/null) && [ -z "$value" ]; then
    plutil -remove "$key" "$plist"
  fi
done
plutil -lint "$plist"
