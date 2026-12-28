#!/bin/sh
# Runs every test, some side by side, and says what failed. Needs INKTOP_TEST_LUAJIT and INKTOP_TEST_DROPBEAR; see the tests themselves.
# Usage: tests/run-all.sh [folder for the results]
cd "$(dirname "$0")/.." || exit 1
OUT="${1:-$(mktemp -d)}"; mkdir -p "$OUT" || exit 1; bad=0
for f in laptop/*.sh tests/*.sh tests/*/*.sh $(find apps -path apps/daily -prune -o -name "*.sh" -print) kindle/inktop/*.sh kindle/inktop/*/*.sh kindle/inktop/*/*/*.sh kindle/documents/*.sh; do
    [ -f "$f" ] && { sh -n "$f" || { echo "syntax: $f"; bad=1; }; }
done
# Each test gets LIMIT seconds, about three times what the slowest one needs. Then it is asked to stop, and 40 seconds later made to.
LIMIT="${INKTOP_TEST_LIMIT:-330}"
# AT_ONCE tests at a time, the next one when one has ended: with all of them, touches come late and pages open slowly, and good tests fail
export OUT LIMIT
run() {
    xargs -P "$1" -n 1 sh -c '
        t="${1##*/}"
        case "$t" in *.sh) with=sh ;; *) with=python3 ;; esac
        timeout -k 40 "$LIMIT" "$with" "$1" < /dev/null > "$OUT/$t.txt" 2>&1
        case $? in 0) result=passed; bad=0 ;; 124 | 137) result="FAILED, stopped after $LIMIT seconds"; bad=1 ;; *) result=FAILED; bad=1 ;; esac
        echo "$t: $result, $(grep -c "^ok" "$OUT/$t.txt") checks passed, $(grep -c "^FAIL" "$OUT/$t.txt") failed"
        exit $bad' sh
}
for t in tests/test-*.sh tests/test-*.py; do [ "$t" = tests/test-pages.py ] || echo "$t"; done | run "${INKTOP_TEST_AT_ONCE:-5}" || bad=1
echo tests/test-pages.py | run 1 || bad=1          # it measures processor time in fractions of a millisecond: by itself
echo "Details are in $OUT"
exit $bad
