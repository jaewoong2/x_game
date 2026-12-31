#!/bin/sh
# 검사를 동시에 돌린다. 이름을 주면 그 검사만 돌린다: test art broadcast remix sound stage tempo web
set -u
cd "$(dirname "$0")/../../../.." || exit 1
logs="$(mktemp -d "${TMPDIR:-/tmp}/hanip-check.XXXXXX")"

if [ $# -eq 0 ]; then
  for f in godot/tests/*test.gd; do
    n="$(basename "$f" .gd)"
    set -- "$@" "${n%_test}"
  done
  set -- "$@" web
fi

one() {
  if [ "$1" = web ]; then
    node --test tests/rhythm.test.cjs
  else
    file="${1}_test"
    [ "$1" = test ] && file=test
    if [ ! -f "godot/tests/$file.gd" ]; then
      echo "godot/tests/$file.gd 파일이 없다"
      return 1
    fi
    ./scripts/run-godot.command --headless --script "res://tests/$file.gd"
  fi
}

for n in "$@"; do
  ( one "$n" >"$logs/$n.log" 2>&1; echo $? >"$logs/$n.code" ) &
done
wait

bad=0
for n in "$@"; do
  code="$(cat "$logs/$n.code")"
  if [ "$code" -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$logs/$n.log"; then
    bad=1
    echo "실패  $n (종료 코드 $code)"
    grep -nE '실패|SCRIPT ERROR|Parse Error|Failed to load|not ok|파일이 없다|ERROR:' "$logs/$n.log" | head -20
  elif [ "$n" = web ]; then
    echo "통과  web: $(grep -E 'pass [0-9]+' "$logs/$n.log" | tail -1)"
  else
    echo "통과  $n: $(grep -v '^[[:space:]]*$' "$logs/$n.log" | tail -1)"
  fi
  grep -nE 'leaked|Leaked|still in use' "$logs/$n.log" | sed 's/^/  종료 경고 /' | head -5
done
echo "전체 기록: $logs"
exit $bad
