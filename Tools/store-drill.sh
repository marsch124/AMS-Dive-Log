#!/bin/bash
# Runs the store drill: the real saving code against real files in a throwaway folder (two "devices" on one file,
# an unreadable file, a damaged file, restore, removed dives, attachments, the change log). Prints one PASS/FAIL line per check.
#   Tools/store-drill.sh         (builds a debug Mac copy first; opens no window; touches no real data)
set -e
cd "$(dirname "$0")/.."
xcodegen generate >/dev/null
xcodebuild -project AMSDiveLog.xcodeproj -scheme AMSDiveLog -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error|BUILD (SUCCEEDED|FAILED)"
OUT="${TMPDIR:-/tmp}/amsdivelog-store-drill.txt"; rm -f "$OUT"
BIN="build/Build/Products/Debug/AMS Dive Log.app/Contents/MacOS/AMSDiveLog"
"$BIN" "-storeDrill:$OUT" >/dev/null 2>&1 & PID=$!
for i in $(seq 1 90); do kill -0 $PID 2>/dev/null || break; sleep 1; done
if kill -0 $PID 2>/dev/null; then kill -9 $PID; echo "FAIL  the drill hung (a hanging check is a failed check)"; exit 99; fi
cat "$OUT"
grep -q "ALL .* CHECKS PASSED" "$OUT"
