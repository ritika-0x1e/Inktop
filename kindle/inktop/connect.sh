#!/bin/sh
# Remote: SSH over Wi-Fi or the USB cable, for laptops that were allowed on the Kindle.
# Usage: connect.sh on [cable] | off | status | wifi | remove <key>       The page, ui/remote.lua, calls these
#        connect.sh answer [once|always|deny]        answers a laptop from a terminal on the Kindle, if the popup is broken
#        connect.sh decide ... | once ...            called by ui/ask.lua and by the SSH server
#
# What is going on is written to one small file, $STATE, and the page shows it. Nothing here draws on the screen.
# Keys only, on one address only, and only while Remote is on. A restart leaves it off.
# Everything runs from a copy in /tmp, because /mnt/us belongs to the laptop when the cable makes the Kindle a USB drive.
# A background part, the monitor, watches the connection and is the one that turns Remote off.

SRC="${INKTOP_HOME:-/mnt/us/inktop}"
KOREADER="${INKTOP_KOREADER:-/mnt/us/koreader}"
# The real path, even if /tmp is a link: running programs are recognised by it.
RUN="$(cd "${INKTOP_TMP:-/tmp}" && pwd -P)/inktop-remote" || exit 1
FROM="$(cd "$(dirname "$0")" && pwd -P)"
[ "${FROM##*/}" = inktop-remote ] && RUN="$FROM"   # the running copy
ROOT="${INKTOP_ROOT:-}"                          # tests put stand-ins for system files here
IDLE_SECONDS="${INKTOP_IDLE_SECONDS:-1800}"
POLL_SECONDS="${INKTOP_POLL_SECONDS:-3}"
CHECK_SECONDS="${INKTOP_CHECK_SECONDS:-15}"         # how often each session is checked; a laptop that left is dropped after a few

LOCK="$RUN.lock"
LOG="$RUN/log"
STATE="$RUN.state"                               # stays after Remote is off, for the reason. A restart clears it
SAVED_KEYS="$SRC/keys"
KEY_NAME=dropbear_ed25519_host_key
ANSWER_SECONDS="${INKTOP_ANSWER_SECONDS:-30}"
KEY_DIR=settings/SSH                             # where KOReader's dropbear looks, below the folder it is started in
PATH="$PATH:/usr/sbin:/sbin"
RESTART_HINT="Restart the Kindle: hold power about 40 seconds."

# --- Small helpers -----------------------------------------------------------------------------------------------------

log() { echo "$(date '+%F %H:%M:%S') $*" >> "$LOG"; }

tell() {  # tell off|starting|on|stopping|problem [name=value]...: what the page should show
    # pid: who will write the next state. If it is gone and the state is not final, the page knows something broke.
    body="$(echo "state=$1"; echo "pid=$$"; shift; for line in "$@"; do printf '%s' "$line" | tr -d '\000-\037'; echo; done)"
    [ "$body" = "$(sed 1d "$STATE" 2>/dev/null)" ] && return
    { echo "at=$(cut -d' ' -f1 /proc/uptime)"; echo "$body"; } > "$STATE.new" && mv "$STATE.new" "$STATE"
}

uptime_seconds() { cut -d. -f1 /proc/uptime; }

is_active() {  # is the monitor running?
    pid="$(cat "$RUN/monitor.pid" 2>/dev/null)"
    [ -n "$pid" ] && [ -d "/proc/$pid" ] && tr '\0' ' ' < "/proc/$pid/cmdline" | grep -qF "$RUN/connect.sh monitor"
}

link_address() {
    ifconfig "$1" 2>/dev/null | sed -n 's/.*inet \(addr:\)\{0,1\}\([0-9][0-9.]*\).*/\2/p' | head -n 1
}

wifi_name() { [ -n "$(link_address "$WIFI")" ] && iwgetid "$WIFI" -r 2>/dev/null; }

plugged_in() { grep -qx configured "$ROOT"/sys/class/udc/*/state 2>/dev/null; }             # is a computer on the cable?

drive_mode() {  # has the cable made the Kindle a USB drive, or is a computer about to?
    # While the cable is our network, a connected computer is what we want.
    [ ! -e "$RUN/cable" ] && plugged_in && return 0
    [ "$(lipc-get-prop com.lab126.volumd driveModeState 2>/dev/null)" = 1 ] && return 0
    ! grep -q ' /mnt/base-us ' "$ROOT/proc/mounts"      # /mnt/us itself stays listed while the laptop has the drive
}

# --- Processes ---------------------------------------------------------------------------------------------------------

running_from() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -F -- "-> $1" | sed 's#.*/proc/\([0-9]*\)/exe.*#\1#'; }
our_sshd() {  # our SSH server and one process per connection. Never KOReader's own server, which runs from another folder
    running_from "$RUN/dropbear"
}

our_asking() { running_from "$RUN/ui/luajit"; }                    # ask.lua and its popup

listener() { cat "$RUN/sshd.pid" 2>/dev/null; }

laptops() {  # one line for each laptop that is logged in, however many sessions it has open
    for p in $(our_sshd | grep -vx "$(listener)"); do
        sed -n "s/^\[$p\] .* auth succeeded for \(.*\):[0-9]*\$/\1/p" "$LOG" | tail -n 1
    done | sort -u
}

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

stop_ssh() {  # ends the server, every open session, and the part that listens for new laptops
    main="$(listener)"
    [ -n "$main" ] && our_sshd | grep -qx "$main" && kill -STOP "$main" 2>/dev/null    # no new connections meanwhile
    all="$(with_children $(our_sshd) $(our_asking) | grep -vx "$$")"
    [ -n "$all" ] || return 0
    kill -TERM $all 2>/dev/null
    [ -n "$main" ] && kill -KILL "$main" 2>/dev/null
    n=0
    while alive $all && [ $n -lt 3 ]; do sleep 1; n=$((n + 1)); done
    kill -KILL $all 2>/dev/null
    sleep 1
    ! alive $all && [ -z "$(our_sshd)$(our_asking)" ]
}

# --- Firewall and sleep. Each leaves a note in $RUN before changing anything, so it can be undone ------------------------

WAYS="in out ask-in ask-out"
rule() {  # rule -I|-D <one of the ways>
    a="$(cat "$RUN/address")"; l="$(cat "$RUN/link")"
    case "$2" in ask-*) port="$ASK_PORT" ;; *) port="$PORT" ;; esac
    case "$2" in
        *in)  iptables "$1" INPUT -i "$l" -d "$a" -p tcp --dport "$port" -j ACCEPT ;;
        *out) iptables "$1" OUTPUT -o "$l" -s "$a" -p tcp --sport "$port" -j ACCEPT ;;
    esac >> "$LOG" 2>&1
}

open_firewall() {
    for way in $WAYS; do
        touch "$RUN/firewall-$way"
        rule -I "$way" || { rm -f "$RUN/firewall-$way"; return 1; }
    done
}

close_firewall() {
    result=0
    for way in $WAYS; do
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

# --- The cable. It is either a drive or a network, never both. Amazon's own service, volumd, does the switch -----------------

switch_cable() {  # switch_cable 1|0: network or drive
    lipc-set-prop -i com.lab126.volumd useUsbForNetwork "$1" >> "$LOG" 2>&1 || return 1
    # volumd changes the driver only after it sees the cable go away.
    sleep 1; lipc-send-event -r 3 -d 2 com.lab126.hal usbUnconfigured >> "$LOG" 2>&1
    sleep 2; lipc-send-event -r 3 -d 2 com.lab126.hal usbPlugOut >> "$LOG" 2>&1
    n=0
    while [ "$([ -e "$ROOT/sys/class/net/$USB_LINK" ] && echo 1 || echo 0)" != "$1" ]; do
        n=$((n + 1)); [ $n -gt 10 ] && return 1
        sleep 1
    done
}

set_cable_address() { ifconfig "$USB_LINK" "$USB_ADDRESS" netmask 255.255.255.0 up >> "$LOG" 2>&1; }

restore_drive() {
    [ -e "$RUN/cable" ] || return 0
    ifconfig "$USB_LINK" down >> "$LOG" 2>&1
    switch_cable 0 && [ "$(lipc-get-prop com.lab126.volumd useUsbForNetwork 2>> "$LOG")" = 0 ] && rm -f "$RUN/cable"
}

# --- Turning off -------------------------------------------------------------------------------------------------------

undo() {  # puts everything back. What could not be put back is named in $LEFT
    LEFT=""
    stop_ssh || LEFT="$LEFT SSH"
    close_firewall || LEFT="$LEFT firewall"
    restore_sleep || LEFT="$LEFT sleep-setting"
    log "undone, except:${LEFT:- nothing}"
    if ! drive_mode; then
        cat "$LOG" >> "$SRC/connect.log" && tail -n 500 "$SRC/connect.log" > "$SRC/connect.log.new" &&
            mv "$SRC/connect.log.new" "$SRC/connect.log" && sync
    fi 2>/dev/null
    # Last of all, and nothing may use /mnt/us after it: a computer on the cable gets the drive at once.
    restore_drive || LEFT="$LEFT cable"
    [ -z "$LEFT" ]
}

close_up() {  # close_up off|problem <reason> <what to do>: undo, tidy up, then say what is true
    # With the cable still in, the computer sees the drive only after a real unplugging (seen on a Paperwhite 4).
    replug=""; [ -e "$RUN/cable" ] && plugged_in && replug=1
    undo; result=$?
    if [ $result = 0 ]; then
        rm -rf "$RUN"
        [ -n "$INKTOP_THEN_ON" ] || tell "$1" "reason=$2" "hint=$3" "clock=$(date +%H:%M)" "replug=$replug"
    else
        tell problem "reason=$2" "hint=This could not be undone:$LEFT. $RESTART_HINT" "stuck=1"
    fi
    return $result
}

fail() { log "FAILED: $1"; close_up problem "$1" "$2"; exit 1; }

ask_off() {
    touch "$RUN/stop"
    n=0
    while is_active && [ $n -lt 20 ]; do sleep 1; n=$((n + 1)); done
    is_active || return 0
    log "the monitor did not answer"
    kill -KILL "$(cat "$RUN/monitor.pid")"
    close_up off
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
    # -K: without it a laptop that left without a goodbye counts as connected for hours, and Remote stays on.
    # -F: it would throw its messages away if it went to the background by itself, and laptops() needs them.
    ( cd "$RUN" && exec setsid ./dropbear -F -E -s -K "$CHECK_SECONDS" -p "$where:$PORT" -P "$RUN/sshd.pid" "$@" ) < /dev/null >> "$LOG" 2>&1 &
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

public_key() {  # the Kindle's own, as ssh writes it
    # The file holds a name and a 64-byte key, 83 bytes in all. The last 32 bytes are the public half.
    [ "$(wc -c < "$RUN/$KEY_DIR/$KEY_NAME")" -eq 83 ] || return 1
    { printf '\000\000\000\013ssh-ed25519\000\000\000\040'; tail -c 32 "$RUN/$KEY_DIR/$KEY_NAME"; } | openssl base64 | tr -d '\n'
}

start_asking() {
    ( cd "$RUN/ui" && exec setsid ./luajit ask.lua "$1" "$ASK_PORT" "$(public_key)" "$RUN/connect.sh" ) < /dev/null >> "$LOG" 2>&1 &
    n=0
    until netstat -ltn 2>/dev/null | grep -qF "$1:$ASK_PORT "; do
        n=$((n + 1)); [ $n -gt 5 ] && return 1
        sleep 1
    done
}

# --- Which laptops are allowed ------------------------------------------------------------------------------------------
# "Always" is a line in $SAVED_KEYS/authorized_keys. "Once" is a line only in the running server's copy, with a command in front that
# lets one connection through.

RUN_LIST="$RUN/$KEY_DIR/authorized_keys"
SAVED_LIST="$SAVED_KEYS/authorized_keys"

is_key() { printf '%s\n' "$1" | grep -qx 'AAAAC3NzaC1lZDI1NTE5AAAAI[A-Za-z0-9+/]\{43\}'; }

without() {  # without <file> <text>: takes the lines with this text out
    [ -e "$1" ] || return 0
    { grep -vF -- "$2" "$1"; true; } > "$1.new" && mv "$1.new" "$1"
}

add_line() {  # A list edited by hand may lack its last line break. Without it two keys would run together.
    [ -s "$1" ] && [ -n "$(tail -c 1 "$1")" ] && echo >> "$1"
    echo "$2" >> "$1" && grep -qxF -- "$2" "$1"
}

decide() {  # decide <name> <key> <code>: asks the owner, and prints once, always or denied
    is_key "$2" || { echo denied; return; }
    rm -f "$RUN/answer"
    printf 'name=%s\ncode=%s\n' "$1" "$3" > "$RUN/request"
    DISPLAY="${DISPLAY:-:0}" "$RUN/ui/luajit" "$RUN/ui/approve.lua" "$1" "$3" "$RUN/answer" "$ANSWER_SECONDS" < /dev/null >> "$LOG" 2>&1
    case $? in
        10) answer=once ;;
        11) answer=always ;;
        12) answer=denied ;;
        13) answer="$(cat "$RUN/answer")" ;;
        *)  log "the popup did not work; waiting for an answer from a terminal"
            n=0; while [ ! -e "$RUN/answer" ] && [ $n -lt "$ANSWER_SECONDS" ]; do sleep 1; n=$((n + 1)); done
            answer="$(cat "$RUN/answer" 2>/dev/null)" ;;
    esac
    rm -f "$RUN/request" "$RUN/answer"
    line="ssh-ed25519 $2 $1"
    case "$answer" in
        always)
            if ! grep -qF -- "ssh-ed25519 $2" "$SAVED_LIST" 2>/dev/null; then
                add_line "$SAVED_LIST" "$line" && sync || { log "the laptop could not be saved"; answer=denied; }
            fi
            [ "$answer" = denied ] || { without "$RUN_LIST" "$2"; add_line "$RUN_LIST" "$line" || answer=denied; } ;;
        once)
            id="$(od -An -tx1 -N8 /dev/urandom | tr -d ' \n')"
            mkdir -p "$RUN/once/$id" && uptime_seconds > "$RUN/once/$id/since" || answer=denied
            grep -q -- "^ssh-ed25519 $2" "$RUN_LIST" ||                                     # already always allowed: nothing to add
                { without "$RUN_LIST" "$2"; add_line "$RUN_LIST" "command=\"exec sh $RUN/connect.sh once $id\",no-port-forwarding $line" || answer=denied; } ;;
        *) answer=denied ;;
    esac
    echo "$answer"
}

once() {  # what the SSH server runs for a laptop that was allowed once: the first connection gets in, others do not
    here="$RUN/once/$1"
    if [ -d "$here" ] && mkdir "$here/used" 2>/dev/null; then
        echo "$PPID" > "$here/by"
        without "$RUN_LIST" "connect.sh once $1\""
    fi
    [ "$(cat "$here/by" 2>/dev/null)" = "$PPID" ] || { echo "This laptop was allowed once, and that was used." >&2; exit 1; }
    [ -z "$SSH_ORIGINAL_COMMAND" ] && exec "${SHELL:-/bin/sh}" -l
    exec "${SHELL:-/bin/sh}" -c "$SSH_ORIGINAL_COMMAND"
}

forget_unused() {  # an "allow once" that nobody used ends after two minutes
    for d in "$RUN"/once/*; do
        [ -d "$d" ] && [ ! -e "$d/used" ] || continue
        [ $(($(uptime_seconds) - $(cat "$d/since"))) -lt 120 ] && continue
        without "$RUN_LIST" "connect.sh once ${d##*/}\""; rm -rf "$d"
    done
}

remove_laptop() {  # remove_laptop <key>: takes it off the list and ends its sessions
    is_key "$1" || return 1
    without "$SAVED_LIST" "$1" && sync
    [ -d "$RUN" ] || return 0
    without "$RUN_LIST" "$1"
    print="$(printf '%s\n' "$1" | openssl base64 -d -A | openssl dgst -sha256 -binary | openssl base64 | tr -d '=\n')"
    for p in $(our_sshd | grep -vx "$(listener)"); do
        grep -F "[$p] " "$LOG" | grep "auth succeeded" | tail -n 1 | grep -qF "SHA256:$print " && kill -KILL $(with_children "$p")
    done 2>/dev/null
    log "a laptop was removed from the list"
}

terminal_answer() {
    [ -e "$RUN/request" ] || { echo "No laptop is asking now."; return 1; }
    cat "$RUN/request"
    case "$1" in
        once | always | deny) echo "$1" > "$RUN/answer.new" && mv "$RUN/answer.new" "$RUN/answer" ;;
        *) echo "Is the code the same on the laptop? Then: sh $SRC/connect.sh answer once|always|deny" ;;
    esac
}

turn_on() {  # turn_on [cable]
    tell starting
    log "turning on ${1:-wifi}"
    [ "$(id -u)" = 0 ] || [ -n "$INKTOP_TEST" ] || fail "It needs to run as root."
    check_device
    drive_mode && fail "The cable is connected to a computer." "Eject the Kindle there, unplug it, then try again."
    address="$(link_address "$WIFI")"
    if [ "$1" = cable ]; then
        [ "${address%.*}" = "${USB_ADDRESS%.*}" ] && fail "This Wi-Fi uses the same addresses as the cable." "Turn Wi-Fi off, then try again."
        address="$USB_ADDRESS"; echo "$USB_LINK" > "$RUN/link"
    else
        [ -n "$address" ] || fail "The Kindle is not on Wi-Fi." "Join a network, then try again."
        echo "$WIFI" > "$RUN/link"
    fi
    echo "$address" > "$RUN/address"

    mkdir -p "$RUN/$KEY_DIR"
    cp "$KOREADER/dropbear" "$KOREADER/libs/libz.so.1" "$RUN/" 2>> "$LOG" && chmod 700 "$RUN/dropbear" ||
        fail "KOReader's SSH server was not found." "Install KOReader first."
    cp "$KOREADER/luajit" "$RUN/ui/" 2>> "$LOG" && chmod 700 "$RUN/ui/luajit" || fail "KOReader's Lua was not found." "Install KOReader first."
    mkdir -p "$SAVED_KEYS" && touch "$SAVED_LIST" && cp "$SAVED_LIST" "$RUN_LIST" || fail "The list of laptops could not be read."
    if [ -e "$SAVED_KEYS/$KEY_NAME" ]; then
        cp "$SAVED_KEYS/$KEY_NAME" "$RUN/$KEY_DIR/" || fail "The Kindle's own key could not be read."
    else
        make_host_key || fail "The Kindle could not make its own key."
    fi
    [ "$(public_key | wc -c)" -eq 68 ] || fail "The Kindle's own key could not be read."

    if [ "$1" = cable ]; then
        touch "$RUN/cable"
        switch_cable 1 || fail "The cable could not be made a network."
        set_cable_address && [ "$(link_address "$USB_LINK")" = "$address" ] || fail "The cable's network got no address."
    fi
    start_sshd "$address" -r "$KEY_DIR/$KEY_NAME" || fail "The SSH server did not start."
    start_asking "$address" || fail "The part that lets new laptops ask did not start."
    stay_awake || fail "The Kindle could not be kept awake."
    open_firewall || fail "The firewall could not be opened."
    setsid sh "$RUN/connect.sh" monitor < /dev/null >> "$LOG" 2>&1 &
    n=0
    until is_active; do
        n=$((n + 1)); [ $n -gt 5 ] && fail "The part that turns Remote off did not start."
        sleep 1
    done
    log "on"
}

# --- The monitor -------------------------------------------------------------------------------------------------------

tell_on() {
    count="$(laptops | grep -c .)"
    [ "$count" = 0 ] || quiet_since="$(uptime_seconds)"
    ends=""; [ "$count" = 0 ] && ends="$((quiet_since + IDLE_SECONDS))"        # in seconds since the Kindle started
    if [ "$link" = "$USB_LINK" ]; then set -- "link=cable"; else set -- "link=wifi" "wifi=$(wifi_name)"; fi
    tell on "address=$address" "$@" "laptops=$count" "ends=$ends" "minutes=$((IDLE_SECONDS / 60))"
}

monitor() {
    trap '' HUP
    address="$(cat "$RUN/address")"; link="$(cat "$RUN/link")"
    quiet_since="$(uptime_seconds)"
    tell_on
    echo $$ > "$RUN/monitor.pid"
    missing=0
    while :; do
        reason=""; hint=""
        now="$(link_address "$link")"
        if [ "$link" = "$USB_LINK" ] && [ "$now" != "$address" ] && [ -e "$ROOT/sys/class/net/$link" ]; then
            set_cable_address; now="$(link_address "$link")"        # volumd may give it another one when the cable is plugged in
        fi
        if [ -n "$now" ]; then missing=0; else missing=$((missing + 1)); fi
        forget_unused
        [ -n "$(our_asking)" ] || { log "the part for new laptops had stopped"; start_asking "$address"; }
        tell_on
        if [ -e "$RUN/stop" ]; then reason=asked
        elif drive_mode; then reason="The cable was connected to a computer."
        elif [ -n "$now" ] && [ "$now" != "$address" ]; then reason="The Wi-Fi address changed."; hint="Turn it on again to use the new one."
        elif [ $missing -ge 2 ] && [ "$link" = "$USB_LINK" ]; then reason="The network over the cable stopped."
        elif [ $missing -ge 2 ]; then reason="Wi-Fi was lost."
        elif ! our_sshd | grep -qx "$(listener)"; then reason="The SSH server stopped by itself."
        elif [ $(($(uptime_seconds) - quiet_since)) -ge "$IDLE_SECONDS" ]; then reason="No laptop was connected for $((IDLE_SECONDS / 60)) minutes."
        fi
        if [ -n "$reason" ]; then
            log "turning off: $reason"
            tell stopping
            [ "$reason" = asked ] && reason=""
            close_up off "$reason" "$hint"
            exit
        fi
        n=0
        while [ $n -lt "$POLL_SECONDS" ] && [ ! -e "$RUN/stop" ]; do sleep 1; n=$((n + 1)); done
    done
}

# --- Start -------------------------------------------------------------------------------------------------------------

take_lock() {  # two quick taps must not run at the same time
    n=0
    until mkdir "$LOCK" 2>/dev/null; do
        if [ ! -d "/proc/$(cat "$LOCK/pid" 2>/dev/null || echo none)" ]; then rm -rf "$LOCK"; continue; fi
        n=$((n + 1)); [ $n -gt 3 ] && return 1
        sleep 1
    done
    echo $$ > "$LOCK/pid"
}

case "$1" in
    on | off | monitor) ;;
    status) if is_active; then echo on; else echo off; fi; exit ;;
    wifi) . "$FROM/device.conf"; wifi_name; exit ;;
    decide) decide "$2" "$3" "$4"; exit ;;
    once) once "$2" ;;
    remove) remove_laptop "$2"; exit ;;
    answer) terminal_answer "$2"; exit ;;
    *) echo "usage: connect.sh on [cable] | off | status | answer"; exit 2 ;;
esac

if [ "$0" != "$RUN/connect.sh" ]; then
    # First part: go on from the copy in /tmp. Never replace the copy while the monitor is using it.
    cd / || exit 1
    take_lock || exit 1
    if ! is_active; then
        if [ -f "$RUN/connect.sh" ]; then                                       # left behind by a crash
            [ "$1" = off ] && exec sh "$RUN/connect.sh" off
            INKTOP_THEN_ON=1 sh "$RUN/connect.sh" off || exit 1
            take_lock || exit 1
        fi
        if [ "$1" = off ]; then tell off; rm -rf "$LOCK"; exit 0; fi
        rm -rf "$RUN"
        ( umask 077; mkdir "$RUN" ) && cp "$FROM/connect.sh" "$FROM/device.conf" "$RUN/" && mkdir "$RUN/ui" &&
            ( [ -d "$FROM/ui" ] && cd "$FROM/ui" || cd "$FROM"; cp ask.lua approve.lua ui.lua style.lua "$RUN/ui/" ) ||
            { tell problem "reason=Its files could not be copied to /tmp."; rm -rf "$RUN" "$LOCK"; exit 1; }
    fi
    exec sh "$RUN/connect.sh" "$@"
fi

. "$RUN/device.conf"
[ "$1" = monitor ] && monitor
trap 'rm -rf "$LOCK"' EXIT
if is_active; then
    [ "$1" = on ] || ask_off
elif [ "$1" = off ]; then
    reason="Remote had stopped by itself."; grep -q '^stuck=' "$STATE" 2>/dev/null && reason=""
    close_up off "$reason" "What was left of it is cleaned up."
else
    turn_on "$2"
fi
