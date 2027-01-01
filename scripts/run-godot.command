#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
engine="${GODOT_BIN:-}"
if [ -z "$engine" ]; then
  for bin in "godot/build/tools/Godot.app/Contents/MacOS/Godot" "/Applications/Godot.app/Contents/MacOS/Godot" "$(command -v godot || true)"; do
    if [ -x "$bin" ]; then engine="$bin"; break; fi
  done
fi
if [ -z "$engine" ]; then
  echo 'Godot 4.8을 설치하거나 GODOT_BIN에 실행 파일 경로를 지정해 주세요.' >&2
  exit 1
fi
if [ ! -d godot/.godot/imported ]; then
  "$engine" --headless --path godot --import
fi
# 자동 검사는 한국어 화면을 기준으로 한다. 기기 언어가 달라도 결과가 같아야 한다.
case "$* " in
  *" --language "*) ;;
  *res://tests/*) set -- --language ko "$@" ;;
esac
exec "$engine" --path godot "$@"
