#!/bin/sh
# Inktop's home.
#   home.sh open    open it, or bring it to the front if it runs
#   home.sh back    the same, after the Home button on a page that the home had opened: Amazon's home does not open next
#   home.sh off     end it. Also over SSH
#   home.sh status
# It runs from a copy in /tmp, never at power-on, and Amazon's home keeps running behind it. A restart gives the normal Kindle.
# Once open, it comes back after every app, until the tile Kindle is tapped: front.lua. After a crash it starts again, once in ten minutes.
# A file named DESKTOP_OFF at the top of the drive keeps it from starting, also after a crash, and ends it the next time it would come back.
cd "$(dirname "$0")" || exit 1
if [ -f ./common.sh ]; then . ./common.sh; else . ../lib/common.sh; fi       # the running copy has everything in one folder
RUN="$TMP/inktop-home"
LOCK="$TMP/inktop-home.lock"                 # holds the number of the one process that may touch $RUN: first "open", then "run"
LOG="$TMP/inktop-home.log"
CRASH_SECONDS=600                           # two crashes within this time: give up

is_ours() { [ -n "$1" ] && tr '\0' ' ' 2>/dev/null < "/proc/$1/cmdline" | grep -q 'home\.sh \(open\|back\|run\)'; } 2>/dev/null
running() { p="$(cat "$LOCK" 2>/dev/null)"; is_ours "$p"; }

# The lock is a file that appears together with its number, by a link or a rename, so nobody ever sees it without one.
hold() { echo "$1" > "$LOCK.$$" && mv "$LOCK.$$" "$LOCK"; }                   # only for whoever has it already
end_left_over() {  # the page and its watchers, when only their script was killed. Sure to be ours: the script is gone, and a program from $RUN is in its group
    case "$1" in "" | 0 | 1 | *[!0-9]*) return ;; esac
    [ -d "/proc/$1" ] && return                                               # the number belongs to another program now
    for q in $(sed -n "s/^\([0-9]*\) (.*) [A-Z] [0-9]* $1 $1 .*/\1/p" /proc/[0-9]*/stat 2>/dev/null); do
        tr '\0' ' ' 2>/dev/null < "/proc/$q/cmdline" | grep -qF "$RUN/" && { kill -KILL "-$1"; return; }
    done
} 2>/dev/null
take_lock() {
    echo $$ > "$LOCK.$$" || return 1
    n=0
    until ln "$LOCK.$$" "$LOCK" 2>/dev/null; do
        old="$(cat "$LOCK" 2>/dev/null)"
        if is_ours "$old" || [ $n -ge 5 ]; then rm -f "$LOCK.$$"; return 1; fi
        n=$((n + 1))
        [ -n "$old" ] || continue                                             # given back just now
        # Left behind by a crash. Only one may replace it, and only while it is still the same one.
        if ln "$LOCK.$$" "$LOCK.clear" 2>/dev/null; then
            if [ "$(cat "$LOCK" 2>/dev/null)" = "$old" ] && mv "$LOCK.$$" "$LOCK"; then
                rm -f "$LOCK.clear"
                end_left_over "$old"
                return 0
            fi
            rm -f "$LOCK.clear"
        elif c="$(cat "$LOCK.clear" 2>/dev/null)" && ! is_ours "$c"; then rm -f "$LOCK.clear"
        else sleep 1; fi
    done
    rm -f "$LOCK.$$"
}
clean_up() { rm -rf "$RUN"; rm -f "$LOCK"; }                                  # in this order: without the lock the folder is not ours
say() { [ -p "$RUN/events" ] && echo "$1" 1<> "$RUN/events"; }               # opened for reading too, so it never waits for a reader
log() { echo "$(cut -d' ' -f1 /proc/uptime) $*" >> "$LOG"; }
watch() { exec lipc-wait-event -m -s 0 "com.lab126.$1" "$2" 2>> "$LOG"; }      # only waits, so it costs nothing while nothing happens

save_log() {                                # small, and only when no computer has the drive
    drive_taken && return
    tail -c 30000 "$LOG" > "$SRC/home.log.new" && mv "$SRC/home.log.new" "$SRC/home.log"
}

case "$1" in
open | back)
    if [ -e "$US/DESKTOP_OFF" ]; then
        note "Inktop is switched off" "There is a file named DESKTOP_OFF at the top of the Kindle's drive. Delete it from a computer to use Inktop's home again."
        exit
    fi
    word=show; [ "$1" = back ] && word=back
    take_lock || { say $word; exit; }                             # only one of two quick taps gets past here
    rm -rf "$RUN"; mkdir "$RUN" 2>/dev/null || { clean_up; exit 1; }
    tested_device || { clean_up; note "Not tested here" "This Kindle or its firmware has not been tested with Inktop. Nothing was changed."; exit 1; }
    if drive_taken; then clean_up; exit 1; fi
    copy_part "$RUN" home || { clean_up; note "Inktop" "Could not copy the home's files. Is KOReader installed, and is there space in /tmp?"; exit 1; }
    # The library's launcher stays in front until this script ends, so the home goes on by itself.
    cd / || { clean_up; exit 1; }
    setsid sh "$RUN/home.sh" run "$1" < /dev/null > /dev/null 2>&1 &
    hold $!                                                       # before this script ends, so that the lock is never without a living owner
    ;;
run)
    hold $$
    cd / || exit 1
    . "$RUN/device.conf"
    INKTOP_OPENED_BY="$$-$(sed 's/.*) //' /proc/$$/stat | cut -d' ' -f20)"          # for the pages it opens: they end when it is gone, see ui.lua
    export INKTOP_OPENED_BY AMAZON_HOME AMAZON_HOME_OPENER LIBRARY_LAUNCHER WIFI
    [ "$(wc -c < "$LOG" 2>/dev/null || echo 0)" -gt 100000 ] && mv "$LOG" "$LOG.old"
    log "home starts"
    mkfifo "$RUN/events" || exit 1
    exec 3<> "$RUN/events"
    watch appmgrd appActivating >&3 &
    watch powerd 'goingToScreenSaver,outOfScreenSaver' >&3 &
    watch volumd driveModeStateChanged >&3 &
    watch winmgr nightModeStateChanged >&3 &
    how=first; last=""; [ "$2" = back ] && how=back
    while :; do
        "$RUN/luajit" "$RUN/home.lua" $how <&3 2>> "$LOG" 3>&-
        code=$?
        [ $code = 0 ] && break
        log "home crashed with $code"
        [ -e "$US/DESKTOP_OFF" ] && { log "DESKTOP_OFF found: not started again"; break; }
        now="$(cut -d. -f1 /proc/uptime)"
        if [ -n "$last" ] && [ $((now - last)) -lt $CRASH_SECONDS ]; then log "GAVE UP: two crashes in $CRASH_SECONDS seconds"; break; fi
        last="$now"; how=again
        sleep 1                                 # Amazon's home is behind ours, so it shows by itself
    done
    log "home ended"
    save_log
    clean_up
    trap '' TERM; kill -TERM 0                  # our own watchers. Apps opened from the home are in groups of their own
    ;;
off)
    running || { echo "The home is not running."; exit; }
    n=0; while running && [ $n -lt 5 ]; do say stop; sleep 1; n=$((n + 1)); done        # asked again: it may only just be starting
    if running; then kill -KILL "-$p" 2>/dev/null || kill -KILL "$p"; clean_up; fi
    echo "The home is off." ;;
status)
    if running; then echo "The home is running."; else echo "The home is not running."; fi
    ;;
*) echo "Usage: $0 open|back|off|status"; exit 1 ;;
esac
