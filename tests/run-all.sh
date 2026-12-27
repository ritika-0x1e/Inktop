#!/bin/sh
# Runs every test, side by side, and says what failed. Needs INKTOP_TEST_LUAJIT and tools/laptop/, and INKTOP_TEST_DROPBEAR for Remote's
# fallback; see the tests themselves. The pretended Kindle has no KOReader. With INKTOP_TEST_KOREADER=1 it has: run it both ways.
# Usage: tests/run-all.sh [folder for the results]
cd "$(dirname "$0")/.." || exit 1
OUT="${1:-$(mktemp -d)}"; mkdir -p "$OUT" || exit 1; bad=0; jobs=""
for f in laptop/*.sh tests/*.sh tests/*/*.sh kindle/inktop/*.sh kindle/inktop/*/*.sh kindle/inktop/*/*/*.sh kindle/documents/*.sh; do
    [ -f "$f" ] && { sh -n "$f" || { echo "syntax: $f"; bad=1; }; }
done
# Each test gets LIMIT seconds, about three times what the slowest one needs. Then it is asked to stop, and 40 seconds later made to.
LIMIT="${INKTOP_TEST_LIMIT:-330}"
start() { timeout -k 40 "$LIMIT" "$1" "$2" < /dev/null > "$OUT/${2##*/}.txt" 2>&1 & jobs="$jobs ${2##*/}:$!"; }
for t in tests/test-*.sh; do start sh "$t"; done
for t in tests/test-*.py; do start python3 "$t"; done
for j in $jobs; do
    t="${j%:*}"
    wait "${j#*:}"
    case $? in 0) result=passed ;; 124 | 137) result="FAILED, stopped after $LIMIT seconds"; bad=1 ;; *) result=FAILED; bad=1 ;; esac
    echo "$t: $result, $(grep -c '^ok' "$OUT/$t.txt") checks passed, $(grep -c '^FAIL' "$OUT/$t.txt") failed"
done
echo "Details are in $OUT"
exit $bad
