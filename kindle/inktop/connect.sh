#!/bin/sh
# Remote: SSH over Wi-Fi, for laptops whose key was added with laptop/add-laptop.sh.
# Usage: connect.sh on | off | toggle | status
#
# Keys only, on the Wi-Fi address only, and only while Remote is on. A restart leaves it off.
# Everything runs from a copy in /tmp, because /mnt/us belongs to the laptop when the cable makes the Kindle a USB drive.
# A background part, the monitor, watches the connection and is the one that turns Remote off.

SRC="${INKTOP_HOME:-/mnt/us/inktop}"
KOREADER="${INKTOP_KOREADER:-/mnt/us/koreader}"
# The real path, even if /tmp is a link: running programs are recognised by it.
RUN="$(cd "${INKTOP_TMP:-/tmp}" && pwd -P)/inktop-remote" || exit 1
ROOT="${INKTOP_ROOT:-}"                          # tests put stand-ins for system files here
IDLE_SECONDS="${INKTOP_IDLE_SECONDS:-1800}"
POLL_SECONDS="${INKTOP_POLL_SECONDS:-3}"
READ_SECONDS="${INKTOP_READ_SECONDS:-8}"           # how long a message stays; the one with the code stays longer
CODE_SECONDS="${INKTOP_CODE_SECONDS:-40}"

LOCK="$RUN.lock"
LOG="$RUN/log"
SAVED_KEYS="$SRC/keys"
KEY_NAME=dropbear_ed25519_host_key
KEY_DIR=settings/SSH                             # where KOReader's dropbear looks, below the folder it is started in
RESTART_HINT="Restart the Kindle: hold power about 40 seconds."

# --- Small helpers -----------------------------------------------------------------------------------------------------

log() { echo "$(date '+%F %H:%M:%S') $*" >> "$LOG"; }

say() {
    eips -c
    row=4
    for line in "$@"; do
        [ -n "$line" ] && eips 2 "$row" "$line"
        row=$((row + 2))
    done
} > /dev/null 2>&1

show() {  # show <seconds> <lines>: a message to read, then the Kindle's own screen again
    # The text is only painted. Touches still reach the app below it, so it must not stay for long.
    # It is painted a second time after 5 seconds, because the library comes back over it after a tap.
    stay="$1"; shift
    say "$@"
    echo "$$ $*" > "$RUN.screen"
    setsid sh -c 'f="$1"; mine="$2"; stay="$3"; app="$4"; open="$5"; shift 5
        newest() { [ "$(cat "$f" 2>/dev/null)" = "$mine" ]; }
        sleep 5
        newest || exit
        eips -c; row=4
        for line in "$@"; do [ -n "$line" ] && eips 2 "$row" "$line"; row=$((row + 2)); done
        sleep "$stay"
        newest || exit
        rm -f "$f"
        [ -n "$app" ] && [ "$(lipc-get-prop com.lab126.appmgrd activeApp)" = "$app" ] || exit     # another app has drawn itself
        [ "$(lipc-get-prop com.lab126.volumd driveModeState)" = 1 ] && exit                       # the USB drive screen is up
        lipc-set-prop com.lab126.appmgrd start "$open"' \
        sh "$RUN.screen" "$$ $*" "$stay" "$HOME_APP" "$HOME_OPEN" "$@" < /dev/null > /dev/null 2>&1 &
}

uptime_seconds() { cut -d. -f1 /proc/uptime; }

is_active() {  # is the monitor running?
    pid="$(cat "$RUN/monitor.pid" 2>/dev/null)"
    [ -n "$pid" ] && [ -d "/proc/$pid" ] && tr '\0' ' ' < "/proc/$pid/cmdline" | grep -qF "$RUN/connect.sh monitor"
}

wifi_address() {
    ifconfig "$WIFI" 2>/dev/null | sed -n 's/.*inet \(addr:\)\{0,1\}\([0-9][0-9.]*\).*/\2/p' | head -n 1
}

drive_mode() {  # has the cable made the Kindle a USB drive, or is a computer about to?
    grep -qx configured "$ROOT"/sys/class/udc/*/state 2>/dev/null && return 0
    [ "$(lipc-get-prop com.lab126.volumd driveModeState 2>/dev/null)" = 1 ] && return 0
    ! grep -q ' /mnt/base-us ' "$ROOT/proc/mounts"      # /mnt/us itself stays listed while the laptop has the drive
}

# --- Processes ---------------------------------------------------------------------------------------------------------

our_sshd() {  # our SSH server and one process per connection. Never KOReader's own server, which runs from another folder
    ls -l /proc/[0-9]*/exe 2>/dev/null | grep -F -- "-> $RUN/dropbear" | sed 's#.*/proc/\([0-9]*\)/exe.*#\1#'
}

listener() { cat "$RUN/sshd.pid" 2>/dev/null; }

connections() { our_sshd | grep -vx "$(listener)"; }

with_children() {  # the given processes and everything they started
    todo="$*"
    while [ -n "$todo" ]; do
        next=""
        for p in $todo; do
            echo "$p"
            next="$next $(grep -l "^PPid:[[:space:]]*$p\$" /proc/[0-9]*/status 2>/dev/null | sed 's#/proc/\([0-9]*\)/.*#\1#')"
        done
        todo="$(echo $next)"
    done
}

alive() { for p in "$@"; do [ -d "/proc/$p" ] && ! grep -q '^State:[[:space:]]*Z' "/proc/$p/status" 2>/dev/null && return 0; done; return 1; }

stop_ssh() {  # ends the server and every open session
    main="$(listener)"
    [ -n "$main" ] && our_sshd | grep -qx "$main" && kill -STOP "$main" 2>/dev/null    # no new connections meanwhile
    all="$(with_children $(our_sshd) | grep -vx "$$")"
    [ -n "$all" ] || return 0
    kill -TERM $all 2>/dev/null
    [ -n "$main" ] && kill -KILL "$main" 2>/dev/null
    n=0
    while alive $all && [ $n -lt 3 ]; do sleep 1; n=$((n + 1)); done
    kill -KILL $all 2>/dev/null
    sleep 1
    ! alive $all && [ -z "$(our_sshd)" ]
}

# --- Firewall and sleep. Each leaves a note in $RUN before changing anything, so it can be undone ------------------------

rule() {  # rule -I|-D in|out
    a="$(cat "$RUN/address")"
    case "$2" in
        in)  iptables "$1" INPUT -i "$WIFI" -d "$a" -p tcp --dport "$PORT" -j ACCEPT ;;
        out) iptables "$1" OUTPUT -o "$WIFI" -s "$a" -p tcp --sport "$PORT" -j ACCEPT ;;
    esac >> "$LOG" 2>&1
}

open_firewall() {
    for way in in out; do
        touch "$RUN/firewall-$way"
        rule -I "$way" || { rm -f "$RUN/firewall-$way"; return 1; }
    done
}

close_firewall() {
    result=0
    for way in in out; do
        if [ -e "$RUN/firewall-$way" ]; then
            if rule -D "$way"; then rm -f "$RUN/firewall-$way"; else result=1; fi
        fi
    done
    return $result
}

sleep_setting() { lipc-get-prop com.lab126.powerd preventScreenSaver 2>> "$LOG"; }
set_sleep() { lipc-set-prop -i com.lab126.powerd preventScreenSaver "$1" >> "$LOG" 2>&1 && [ "$(sleep_setting)" = "$1" ]; }

stay_awake() {
    before="$(sleep_setting)"
    case "$before" in 0 | 1) ;; *) return 1 ;; esac
    echo "$before" > "$RUN/sleep-before"
    set_sleep 1
}

restore_sleep() {
    [ -e "$RUN/sleep-before" ] || return 0
    set_sleep "$(cat "$RUN/sleep-before")" && rm -f "$RUN/sleep-before"
}

# --- Turning off -------------------------------------------------------------------------------------------------------

undo() {  # puts everything back. What could not be put back is named in $LEFT
    LEFT=""
    stop_ssh || LEFT="$LEFT SSH"
    close_firewall || LEFT="$LEFT firewall"
    restore_sleep || LEFT="$LEFT sleep-setting"
    log "undone, except:${LEFT:- nothing}"
    [ -z "$LEFT" ]
}

close_up() {  # close_up <first line> <second line>: undo, tell the owner what is true, keep the log, tidy up
    if undo; then
        show "$READ_SECONDS" "$1" "$2" "$3"
        result=0
    else
        show "$CODE_SECONDS" "$1" "$2" "$3" "This could not be undone:$LEFT" "$RESTART_HINT"
        result=1
    fi
    if ! drive_mode; then
        cat "$LOG" >> "$SRC/connect.log" && tail -n 500 "$SRC/connect.log" > "$SRC/connect.log.new" &&
            mv "$SRC/connect.log.new" "$SRC/connect.log"
    fi 2>/dev/null
    [ $result = 0 ] && rm -rf "$RUN"
    return $result
}

fail() { log "FAILED: $1"; close_up "Remote did not start." "$1" "$2"; exit 1; }

ask_off() {
    touch "$RUN/stop"
    n=0
    while is_active && [ $n -lt 20 ]; do sleep 1; n=$((n + 1)); done
    is_active || return 0
    log "the monitor did not answer"
    kill -KILL "$(cat "$RUN/monitor.pid")"
    close_up "Remote is off."
}

# --- Turning on --------------------------------------------------------------------------------------------------------

check_device() {
    board="$(tr '\0' '\n' < "$ROOT/proc/device-tree/compatible" 2>/dev/null | head -n 1)"
    screen="$(eips -i 2>/dev/null | sed -n 's/.*xres: *\([0-9]*\).*yres: *\([0-9]*\).*/\1x\2/p' | head -n 1)"
    firmware="$(sed -n 's/^Kindle \([0-9.]*\).*/\1/p' "$ROOT/etc/prettyversion.txt" 2>/dev/null)"
    [ "$board" = "$DEVICE_BOARD" ] && [ "$screen" = "$DEVICE_SCREEN" ] ||
        fail "This Kindle model has not been tested." "Found: ${board:-unknown board}, ${screen:-unknown screen}"
    [ "$firmware" = "$DEVICE_FIRMWARE" ] ||
        fail "This firmware has not been tested: ${firmware:-unknown}" "Tested: $DEVICE_FIRMWARE"
}

listening_on() { netstat -ltn 2>/dev/null | grep -qF "$1:$PORT "; }

start_sshd() {  # start_sshd <address> <more options>
    where="$1"; shift
    # -s: no passwords. -E: log to our file.
    ( cd "$RUN" && ./dropbear -E -s -p "$where:$PORT" -P "$RUN/sshd.pid" "$@" ) < /dev/null >> "$LOG" 2>&1 || return 1
    n=0
    until listening_on "$where" && our_sshd | grep -qx "$(listener)"; do
        n=$((n + 1)); [ $n -gt 5 ] && return 1
        sleep 1
    done
}

make_host_key() {
    # dropbear makes its key when somebody first connects. Do that here, inside the Kindle, so that the
    # fingerprint can be shown before a laptop connects.
    start_sshd 127.0.0.1 -R || return 1
    HOME="$RUN" "$KOREADER/dbclient" -y -y -o BatchMode=yes -p "$PORT" root@127.0.0.1 true < /dev/null >> "$LOG" 2>&1 &
    n=0
    until [ -s "$RUN/$KEY_DIR/$KEY_NAME" ] || [ $n -ge 15 ]; do sleep 1; n=$((n + 1)); done
    stop_ssh || return 1
    rm -f "$RUN/sshd.pid"
    [ -s "$RUN/$KEY_DIR/$KEY_NAME" ] || return 1
    cp "$RUN/$KEY_DIR/$KEY_NAME" "$SAVED_KEYS/$KEY_NAME.new" && mv "$SAVED_KEYS/$KEY_NAME.new" "$SAVED_KEYS/$KEY_NAME" && sync
}

fingerprint() {  # the same text ssh shows on the laptop
    # The file holds a name and a 64-byte key, 83 bytes in all. The last 32 bytes are the public half.
    [ "$(wc -c < "$RUN/$KEY_DIR/$KEY_NAME")" -eq 83 ] || return 1
    sum="$({ printf '\000\000\000\013ssh-ed25519\000\000\000\040'; tail -c 32 "$RUN/$KEY_DIR/$KEY_NAME"; } |
        openssl dgst -sha256 -binary | openssl base64 | tr -d '=\n')"
    [ ${#sum} -eq 43 ] && echo "SHA256:$sum"
}

turn_on() {
    log "turning on"
    [ "$(id -u)" = 0 ] || [ -n "$INKTOP_TEST" ] || fail "It needs to run as root."
    check_device
    drive_mode && fail "The cable is connected to a computer." "Eject, unplug, then tap Remote again."
    grep -q '^ssh-' "$SAVED_KEYS/authorized_keys" 2>/dev/null ||
        fail "No laptop has been added yet." "Run laptop/add-laptop.sh first."
    address="$(wifi_address)"
    [ -n "$address" ] || fail "The Kindle is not on Wi-Fi." "Join a network, then tap Remote again."
    echo "$address" > "$RUN/address"

    say "Remote is starting..."
    mkdir -p "$RUN/$KEY_DIR"
    cp "$KOREADER/dropbear" "$KOREADER/libs/libz.so.1" "$RUN/" 2>> "$LOG" && chmod 700 "$RUN/dropbear" ||
        fail "KOReader's SSH server was not found." "Install KOReader first."
    cp "$SAVED_KEYS/authorized_keys" "$RUN/$KEY_DIR/" || fail "The laptop keys could not be read."
    if [ -e "$SAVED_KEYS/$KEY_NAME" ]; then
        cp "$SAVED_KEYS/$KEY_NAME" "$RUN/$KEY_DIR/" || fail "The Kindle's own key could not be read."
    else
        make_host_key || fail "The Kindle could not make its own key."
    fi
    code="$(fingerprint)" || fail "The Kindle's key fingerprint could not be read."

    start_sshd "$address" -r "$KEY_DIR/$KEY_NAME" || fail "The SSH server did not start."
    stay_awake || fail "The Kindle could not be kept awake."
    open_firewall || fail "The firewall could not be opened."
    setsid sh "$RUN/connect.sh" monitor < /dev/null >> "$LOG" 2>&1 &
    n=0
    until is_active; do
        n=$((n + 1)); [ $n -gt 5 ] && fail "The part that turns Remote off did not start."
        sleep 1
    done
    log "on"
    show "$CODE_SECONDS" "Remote is ON. On the laptop, run:" "./connect.sh $address" "" "First time only, compare this code with the laptop:" "$code" \
        "" "Please do not tap. Home comes back in under a minute," "and Remote stays on. Tap Remote again to turn it off."
}

# --- The monitor -------------------------------------------------------------------------------------------------------

monitor() {
    trap '' HUP
    echo $$ > "$RUN/monitor.pid"
    address="$(cat "$RUN/address")"
    quiet_since="$(uptime_seconds)"
    missing=0
    while :; do
        reason=""
        now="$(wifi_address)"
        if [ -n "$now" ]; then missing=0; else missing=$((missing + 1)); fi
        [ -n "$(connections)" ] && quiet_since="$(uptime_seconds)"
        if [ -e "$RUN/stop" ]; then reason="You turned it off."
        elif drive_mode; then reason="The cable was connected to a computer."
        elif [ -n "$now" ] && [ "$now" != "$address" ]; then reason="The Wi-Fi address changed. Tap Remote to start again."
        elif [ $missing -ge 2 ]; then reason="Wi-Fi was lost."
        elif ! our_sshd | grep -qx "$(listener)"; then reason="The SSH server stopped by itself."
        elif [ $(($(uptime_seconds) - quiet_since)) -ge "$IDLE_SECONDS" ]; then reason="Nobody was connected for a while."
        fi
        if [ -n "$reason" ]; then
            log "turning off: $reason"
            close_up "Remote is off." "$reason"
            exit
        fi
        sleep "$POLL_SECONDS"
    done
}

# --- Start -------------------------------------------------------------------------------------------------------------

take_lock() {  # two quick taps must not run at the same time
    if ! mkdir "$LOCK" 2>/dev/null; then
        [ -d "/proc/$(cat "$LOCK/pid" 2>/dev/null || echo none)" ] && return 1
        rm -rf "$LOCK"; mkdir "$LOCK" || return 1
    fi
    echo $$ > "$LOCK/pid"
}

case "$1" in
    on | off | toggle | monitor) ;;
    status) if is_active; then echo on; else echo off; fi; exit ;;
    *) echo "usage: connect.sh on|off|toggle|status"; exit 2 ;;
esac

if [ "$0" != "$RUN/connect.sh" ]; then
    # First part: go on from the copy in /tmp. Never replace the copy while the monitor is using it.
    cd / || exit 1
    take_lock || exit 1
    if ! is_active; then
        if [ -f "$RUN/connect.sh" ]; then exec sh "$RUN/connect.sh" off; fi     # left behind by a crash
        if [ "$1" = off ]; then rm -rf "$LOCK"; exit 0; fi
        rm -rf "$RUN"
        ( umask 077; mkdir "$RUN" ) && cp "$SRC/connect.sh" "$SRC/device.conf" "$RUN/" ||
            { show "$READ_SECONDS" "Remote did not start." "Its files could not be copied to /tmp."; rm -rf "$RUN" "$LOCK"; exit 1; }
    fi
    exec sh "$RUN/connect.sh" "$1"
fi

. "$RUN/device.conf"
[ "$1" = monitor ] && monitor
trap 'rm -rf "$LOCK"' EXIT
if is_active; then
    [ "$1" = on ] || ask_off
elif [ "$1" = off ]; then
    close_up "Remote is off." "It had stopped by itself. Tap again to turn it on."
else
    turn_on
fi
