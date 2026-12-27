#!/bin/sh
# Name: Show Inktop's logs
found=no
for f in "${INKTOP_TMP:-/tmp}"/inktop-*.log; do
    [ -s "$f" ] || continue
    found=yes
    echo "== ${f##*/}"; tail -n 25 "$f"; echo
done
[ $found = yes ] || echo "No log has anything in it."
