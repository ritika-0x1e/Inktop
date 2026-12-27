#!/bin/sh
# Opens one of Inktop's pages: open.sh remote
# It runs from a copy in /tmp. That leaves /mnt/us free for a laptop on the cable, and the page can go on while Inktop is updated.
# What goes wrong is written to /tmp/inktop-ui.log.
SRC="${INKTOP_HOME:-/mnt/us/inktop}"
TMP="${INKTOP_TMP:-/tmp}"
RUN="$TMP/inktop-ui"
LOG="$TMP/inktop-ui.log"

if [ "$0" != "$RUN/open.sh" ]; then
    exec 2>> "$LOG"
    mkdir -p "$RUN" || exit 1
    . "$SRC/tools.sh"
    copy_tool luajit "$RUN/luajit" || { echo "Could not copy luajit" >&2; exit 1; }
    for f in "$SRC/tools.sh" "$SRC/connect.sh" "$SRC/device.conf" "$SRC"/ui/*; do     # only what changed; a page may be open
        to="$RUN/${f##*/}"
        cmp -s "$f" "$to" || { cp "$f" "$to.new" && mv "$to.new" "$to"; } || { echo "Could not copy $f" >&2; exit 1; }
    done
    exec sh "$RUN/open.sh" "$1"
fi

cd / || exit 1
export DISPLAY="${DISPLAY:-:0}"
exec "$RUN/luajit" "$RUN/$1.lua" 2>> "$LOG"
