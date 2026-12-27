#!/bin/sh
# Opens one of Inktop's screens as a program of its own: app.sh <part> [words for it]
# Stays until the screen is closed. What goes wrong is written to /tmp/inktop-<part>.log.
. "$(dirname "$0")/tools.sh"
. "$(dirname "$0")/lib/common.sh"
part="$1"; shift
case "$part" in ""|*[!a-z]*) echo "Usage: $0 <part>"; exit 1 ;; esac
[ -f "$SRC/$part/$part.lua" ] || { note "Not installed" "The part \"$part\" is not on this Kindle."; exit 1; }
RUN="$TMP/inktop-app-$part"
LOG="$TMP/inktop-$part.log"
exec 2> "$LOG"
tested_device || { note "Not tested here" "This Kindle or its firmware has not been tested with Inktop. Nothing was changed."; exit 1; }
if drive_taken; then note "The drive is in use" "A computer has the Kindle's drive. Eject it there, then try again."; exit 1; fi
copy_part "$RUN" "$part" || { note "Inktop" "Could not copy the files for this screen. Is /tmp full?"; exit 1; }
cd / || exit 1
# What the Kindle tells while the screen is open: a computer takes the drive, dark mode. These only wait.
EVENTS="$RUN/events.$$"
mkfifo "$EVENTS" && exec 3<> "$EVENTS" && rm -f "$EVENTS" || exit 1
lipc-wait-event -m -s 0 com.lab126.volumd driveModeStateChanged >&3 2> /dev/null < /dev/null & one=$!
lipc-wait-event -m -s 0 com.lab126.winmgr nightModeStateChanged >&3 2> /dev/null < /dev/null & two=$!
trap 'kill $one $two 2>/dev/null' EXIT
trap 'exit 1' TERM INT HUP
export INKTOP_RUN="$RUN"
"$RUN/luajit" "$RUN/$part.lua" "$@" <&3 3>&-
