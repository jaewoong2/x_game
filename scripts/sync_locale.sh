#!/bin/sh
# 번역 파일을 원본(ko.po)에 맞춘다. 새 문구를 ko.po에 적은 뒤, 또는 locales.json에 언어를 더한 뒤 실행한다.
#   ./scripts/sync_locale.sh          messages.pot을 다시 만들고 모든 언어에 새 키를 넣는다
#   ./scripts/sync_locale.sh --check  고치지 않고 빠진 번역과 형식만 확인한다
set -eu
cd "$(dirname "$0")/../godot/locale"
for tool in msgfilter msgmerge msgfmt msgattrib python3; do
  command -v "$tool" >/dev/null || { echo "$tool 이 필요합니다. macOS에서는 brew install gettext" >&2; exit 1; }
done
codes=$(python3 -c 'import json; print(*[x["code"] for x in json.load(open("locales.json"))["locales"]])')
if [ "${1:-}" != --check ]; then
  # 원본의 번역 칸만 비운 것이 messages.pot이다.
  msgfilter --no-wrap --keep-header -i ko.po -o messages.pot sed -e d
  for code in $codes; do
    [ "$code" = ko ] && continue
    [ -f "$code.po" ] || msginit --no-translator --no-wrap -i messages.pot -l "$code" -o "$code.po"
    msgmerge --quiet --update --backup=none --no-wrap --no-fuzzy-matching "$code.po" messages.pot
    msgattrib --no-obsolete --no-wrap -o "$code.po" "$code.po"   # 원본에서 지운 문구는 번역에서도 지운다.
  done
  python3 ../../scripts/locale_files.py project ../project.godot
fi
bad=0
for code in $codes; do
  msgfmt --check -o /dev/null "$code.po" || bad=1
  left=$(msgattrib --untranslated --no-wrap "$code.po" | grep -c '^msgid "[A-Z]' || true)
  echo "$code: 번역이 빈 문구 ${left}개"
  [ "$left" = 0 ] || bad=1
done
exit $bad
