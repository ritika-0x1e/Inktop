#!/bin/sh
# Takeover test, part 1 of docs/home-plan.md: can our page come back to the front by itself? Throwaway, deleted after the test.
#   run.sh start    open the page, or bring it back if it is running
#   run.sh stop     end it, also over SSH
# It runs from a copy in /tmp and changes nothing of Amazon's. A restart of the Kindle ends it.
SRC="${INKTOP_HOME:-/mnt/us/inktop}"
KOREADER="${INKTOP_KOREADER:-/mnt/us/koreader}"
TMP="$(cd "${INKTOP_TMP:-/tmp}" && pwd -P)" || exit 1
ROOT="${INKTOP_ROOT:-}"
RUN="$TMP/inktop-takeover"
LOG="$TMP/inktop-takeover.log"
export RUN

running() { p="$(cat "$RUN/pid" 2>/dev/null)" && [ -n "$p" ] && tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -qF "$RUN/run.sh run"; }
say() { echo "$1" 1<> "$RUN/events"; }                # opened for reading too, so it never waits for a reader

watch() { lipc-wait-event -m -s 0 "com.lab126.$1" "$2" 2>> "$LOG"; }      # only waits, so it costs nothing while nothing happens

case "$1" in
start)
    if running; then say resume; exit; fi
    rm -rf "$RUN"; mkdir -p "$RUN" || exit 1
    cp "$KOREADER/luajit" "$SRC/device.conf" "$SRC/ui/ui.lua" "$SRC/ui/style.lua" "$SRC/takeover/run.sh" \
        "$SRC/takeover/takeover.lua" "$SRC/takeover/apps.txt" "$RUN/" || exit 1
    chmod 700 "$RUN/luajit"
    cd / && setsid sh "$RUN/run.sh" run < /dev/null > /dev/null 2>&1 &
    ;;
run)
    echo $$ > "$RUN/pid"
    export DISPLAY="${DISPLAY:-:0}"
    cd / || exit 1
    . "$RUN/device.conf"
    board="$(tr '\0' '\n' < "$ROOT/proc/device-tree/compatible" 2>/dev/null | head -n 1)"
    firmware="$(sed -n 's/^Kindle \([0-9.]*\).*/\1/p' "$ROOT/etc/prettyversion.txt" 2>/dev/null)"
    untested=""; [ "$board" = "$DEVICE_BOARD" ] && [ "$firmware" = "$DEVICE_FIRMWARE" ] || untested=untested
    : > "$LOG"
    mkfifo "$RUN/events" || exit 1
    exec 3<> "$RUN/events"
    if [ -z "$untested" ]; then
        watch appmgrd 'appActivating,processExited' >&3 &
        watch powerd 'goingToScreenSaver,outOfScreenSaver' >&3 &
        watch volumd driveModeStateChanged >&3 &
    fi
    "$RUN/luajit" "$RUN/takeover.lua" $untested <&3 2>> "$LOG"
    echo "$(cut -d' ' -f1 /proc/uptime) page ended with $?" >> "$LOG"
    # Keep the log, unless a computer has the drive.
    if grep -q ' /mnt/base-us ' "$ROOT/proc/mounts" && ! grep -qx configured "$ROOT"/sys/class/udc/*/state 2>/dev/null; then
        cp "$LOG" "$SRC/takeover/log.txt" && sync
    fi
    rm -rf "$RUN"
    trap '' TERM; kill -TERM 0                       # our own watchers. Apps opened from the page are in groups of their own
    ;;
stop)
    running || { echo "Not running."; exit; }
    p="$(cat "$RUN/pid")"; say stop
    n=0; while [ -d "/proc/$p" ] && [ $n -lt 5 ]; do sleep 1; n=$((n + 1)); done
    [ -d "/proc/$p" ] && { kill -KILL "-$p"; rm -rf "$RUN"; }
    echo "Stopped." ;;
*) echo "Usage: $0 start|stop"; exit 1 ;;
esac
