#!/bin/bash
# End-to-end test of a Debug build. Keyhold must already have Accessibility access.
# It locks the keyboard for a few seconds at a time; total run is about 25 s.
set -u
cd "$(dirname "$0")/.."
APP="$PWD/build/Build/Products/Debug/Keyhold.app"
OUT="$(mktemp -d)"
status=0
for mode in full crash after-crash; do
  pkill -x Keyhold 2>/dev/null; sleep 0.5
  open -n -W "$APP" --args -NSTreatUnknownArgumentsAsOpen NO --self-test "$mode" "$OUT/$mode.txt"
  echo "== $mode =="
  cat "$OUT/$mode.txt" 2>/dev/null || { echo "FAIL no result written"; status=1; }
  grep -q "^FAIL\|RESULT FAIL" "$OUT/$mode.txt" 2>/dev/null && status=1
done
exit $status
