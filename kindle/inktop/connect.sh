#!/bin/sh
# Remote: SSH over Wi-Fi or the USB cable, for laptops that were allowed on the Kindle.
# Usage: connect.sh on [cable] | off | status | wifi | remove <key>       The page, ui/remote.lua, calls these
#        connect.sh answer [once|always|deny]        answers a laptop from a terminal on the Kindle, if the popup is broken
#        connect.sh decide ... | once ... | login    called by ui/ask.lua and by the SSH server
#
# What is going on is written to one small file, $STATE, and the page shows it. Nothing here draws on the screen.
# Keys only, on one address only, and only while Remote is on. A restart leaves it off.
# Everything runs from a copy in /tmp, because /mnt/us belongs to the laptop when the cable makes the Kindle a USB drive.
# Remote is on for 2 hours at most: the end is fixed when it is turned on, and nothing moves it.
# Two background parts: the monitor watches the connection and turns Remote off; the watcher does it when the monitor is gone or stuck. If
# the watcher is gone, the monitor turns Remote off.

SRC="${INKTOP_HOME:-/mnt/us/inktop}"
KOREADER="${INKTOP_KOREADER:-/mnt/us/koreader}"
# The real path, even if /tmp is a link: running programs are recognised by it.
RUN="$(cd "${INKTOP_TMP:-/tmp}" && pwd -P)/inktop-remote" || exit 1
FROM="$(cd "$(dirname "$0")" && pwd -P)"
[ "${FROM##*/}" = inktop-remote ] && RUN="$FROM"   # the running copy
ROOT="${INKTOP_ROOT:-}"                          # tests put stand-ins for system files here
IDLE_SECONDS="${INKTOP_IDLE_SECONDS:-1800}"
POLL_SECONDS="${INKTOP_POLL_SECONDS:-3}"
WIFI_WAIT_SECONDS="${INKTOP_WIFI_WAIT_SECONDS:-180}"        # so long it waits for a Wi-Fi that was lost
AWAKE_SECONDS="${INKTOP_AWAKE_SECONDS:-60}"         # how often the Kindle's idle timer starts anew
MOST_MINUTES=120                                 # the longest that Remote stays on. remote_minutes in settings.conf can make it shorter
CHECK_SECONDS="${INKTOP_CHECK_SECONDS:-15}"         # how often each session is checked; a laptop that left is dropped after a few

LOCK="$RUN.busy"                                 # see take_lock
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
    { echo "at=$(cut -d' ' -f1 /proc/uptime)"; echo "$body"; } 2>/dev/null > "$STATE.new" && mv "$STATE.new" "$STATE" ||
        { rm -f "$STATE.new"; echo "/tmp cannot be written, is it full? $body" >&2; return 1; }            # the page finds out by itself
}

uptime_seconds() { cut -d. -f1 /proc/uptime; }

part_runs() {  # part_runs monitor|watcher
    pid="$(cat "$RUN/$1.pid" 2>/dev/null)"
    [ -n "$pid" ] && [ -d "/proc/$pid" ] && tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline" | grep -qF "$RUN/connect.sh $1"
}
is_active() { part_runs monitor; }

# --- The time limit. Seconds since the Kindle started, not the clock: a changed clock makes no difference ----------------------

limit_minutes() {  # from settings.conf. Missing, wrong or too long means the most
    m="$(sed -n 's/^[[:space:]]*remote_minutes[[:space:]]*=//p' "$SRC/settings.conf" 2>/dev/null | tail -n 1 | tr -d ' \r')"
    case "$m" in [1-9] | [1-9][0-9] | [1-9][0-9][0-9]) [ "$m" -le $MOST_MINUTES ] || m=$MOST_MINUTES ;; *) m=$MOST_MINUTES ;; esac
    echo "$m"
}
fix_end() {
    limit_minutes > "$RUN/minutes"
    end=$(($(uptime_seconds) + ${INKTOP_LIMIT_SECONDS:-$(($(limit_minutes) * 60))}))
    echo "$end" > "$RUN/end" && [ "$(cat "$RUN/end")" = "$end" ]
} 2>> "$LOG"
seconds_past_end() {  # below 0 before the end. A missing or damaged end counts as long past
    e="$(cat "$RUN/end" 2>/dev/null)"
    case "$e" in "" | *[!0-9]*) echo 99999 ;; *) echo $(($(uptime_seconds) - e)) ;; esac
}
past_end() { [ "$(seconds_past_end)" -ge 0 ]; }
limit_reason() {
    m="$(cat "$RUN/minutes" 2>/dev/null)"
    case "$m" in 120) m="2 hours" ;; 60) m="1 hour" ;; 1) m="1 minute" ;; *) m="${m:-?} minutes" ;; esac
    echo "Remote was on for $m and turned off."
}
# While the Wi-Fi is lost, and until it is sure that the same one is back, $RUN/waiting is there and nobody gets in.
may_enter() { ! past_end && [ ! -e "$RUN/waiting" ] && { is_active || part_runs watcher; }; }             # asked for every login, so also right after a long sleep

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

# While Remote is on, the Kindle's idle timer is started anew once a minute, so it does not fall asleep by itself and the power button works as always.
# preventScreenSaver would block the button too. It is only used when the timer cannot be written, and is 0 whenever Remote has ended.
# If the monitor dies, the Kindle simply sleeps as normal.
prevent() { lipc-get-prop com.lab126.powerd preventScreenSaver 2>> "$LOG"; }
set_prevent() { lipc-set-prop -i com.lab126.powerd preventScreenSaver "$1" >> "$LOG" 2>&1 && [ "$(prevent)" = "$1" ]; }
restart_timer() { lipc-set-prop -i com.lab126.powerd touchScreenSaverTimeout 1 >> "$LOG" 2>&1; }
is_locked() { case "$(lipc-get-prop -s com.lab126.powerd state 2>/dev/null)" in *creenSaver* | *uspend*) return 0 ;; esac; return 1; }

hold_awake() {  # the second choice: the power button does nothing meanwhile, and the page says so
    touch "$RUN/button-off" && set_prevent 1 && return 0
    rm -f "$RUN/button-off"; return 1
}

keep_awake() {
    [ -e "$RUN/button-off" ] && return 0
    is_locked && return 0                        # never wake it. The monitor turns Remote off
    restart_timer && return 0
    log "the idle timer cannot be started anew: preventScreenSaver is used"
    hold_awake
}

stay_awake() {
    touch "$RUN/awake" || return 1
    if [ "$(prevent)" = 0 ] || set_prevent 0; then keep_awake; else hold_awake; fi
}

allow_sleep() {
    [ -e "$RUN/awake" ] || return 0
    if [ "$(prevent)" = 0 ] || set_prevent 0; then rm -f "$RUN/awake" "$RUN/button-off"; else return 1; fi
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
    allow_sleep || LEFT="$LEFT sleep-setting"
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
        mv "$RUN" "$RUN.gone.$$" && rm -rf "$RUN.gone.$$"             # gone in one step, so nobody finds half of it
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
    if ! is_active; then
        [ -d "$RUN" ] || return 0
        grep -q '^stuck=' "$STATE" 2>/dev/null && return 1            # it has said what it could not undo
        log "the monitor ended before it was done"; close_up off; return
    fi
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
LOGIN="command=\"exec sh $RUN/connect.sh login\""         # in front of each key in the server's copy: asks may_enter, then goes on as usual

with_login() {  # the list, with $LOGIN in front of each key. A line that has a command of its own keeps that
    sed -e '/^[[:space:]]*#/b' -e '/^[[:space:]]*$/b' -e "s#^ssh-#$LOGIN &#;t" -e "s#^ecdsa-#$LOGIN &#;t" -e "s#^sk-#$LOGIN &#;t" \
        -e '/command=/b' -e "s#^#$LOGIN,#" "$1"
}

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
    is_key "$2" && may_enter || { echo denied; return; }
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
    may_enter || answer=denied                  # the end may have come while the popup was open
    line="ssh-ed25519 $2 $1"
    case "$answer" in
        always)
            if ! grep -qF -- "ssh-ed25519 $2" "$SAVED_LIST" 2>/dev/null; then
                add_line "$SAVED_LIST" "$line" && sync || { log "the laptop could not be saved"; answer=denied; }
            fi
            [ "$answer" = denied ] || { without "$RUN_LIST" "$2"; add_line "$RUN_LIST" "$LOGIN $line" || answer=denied; } ;;
        once)
            id="$(od -An -tx1 -N8 /dev/urandom | tr -d ' \n')"
            mkdir -p "$RUN/once/$id" && uptime_seconds > "$RUN/once/$id/since" || answer=denied
            grep -qF -- "$LOGIN ssh-ed25519 $2" "$RUN_LIST" ||                                     # already always allowed: nothing to add
                { without "$RUN_LIST" "$2"; add_line "$RUN_LIST" "command=\"exec sh $RUN/connect.sh once $id\",no-port-forwarding $line" || answer=denied; } ;;
        *) answer=denied ;;
    esac
    echo "$answer"
}

login() {  # what the SSH server runs for every session of a laptop, in place of its command
    [ -e "$RUN/waiting" ] && is_active && { echo "The Kindle had lost its Wi-Fi and looks whether it is the same again. Try again in a few seconds." >&2; exit 1; }
    may_enter || { echo "Remote has turned off. Turn it on again on the Kindle." >&2; exit 1; }
    wanted="$SSH_ORIGINAL_COMMAND"; unset SSH_ORIGINAL_COMMAND
    [ -z "$wanted" ] && exec "${SHELL:-/bin/sh}" -l
    exec "${SHELL:-/bin/sh}" -c "$wanted"
}

once() {  # what the SSH server runs for a laptop that was allowed once: the first connection gets in, others do not
    here="$RUN/once/$1"
    if [ -d "$here" ] && mkdir "$here/used" 2>/dev/null; then
        echo "$PPID" > "$here/by"
        without "$RUN_LIST" "connect.sh once $1\""
    fi
    [ "$(cat "$here/by" 2>/dev/null)" = "$PPID" ] || { echo "This laptop was allowed once, and that was used." >&2; exit 1; }
    login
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

start_part() {  # start_part monitor|watcher
    setsid sh "$RUN/connect.sh" "$1" < /dev/null >> "$LOG" 2>&1 &
    n=0
    until part_runs "$1"; do n=$((n + 1)); [ $n -gt 5 ] && return 1; sleep 1; done
}

turn_on() {  # turn_on [cable]
    tell starting
    rm -rf "$RUN".gone.*
    log "turning on ${1:-wifi}"
    fix_end || fail "The time limit could not be set." "Is /tmp full? $RESTART_HINT"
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
    mkdir -p "$SAVED_KEYS" && touch "$SAVED_LIST" && with_login "$SAVED_LIST" > "$RUN_LIST" || fail "The list of laptops could not be read."
    start_part watcher || fail "The part that watches over the time limit did not start."     # before anything is open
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
    start_part monitor || fail "The part that turns Remote off did not start."
    log "on, for $(cat "$RUN/minutes") minutes at most"
}

# --- The monitor -------------------------------------------------------------------------------------------------------

tell_on() {
    count="$(laptops | grep -c .)"
    logins="$(grep -c " auth succeeded for " "$LOG")"          # also those that came and went between two looks
    [ "$count" = 0 ] && [ "$logins" = "$logins_before" ] || quiet_since="$(uptime_seconds)"
    logins_before="$logins"
    ends=""; [ "$count" = 0 ] && ends="$((quiet_since + IDLE_SECONDS))"        # in seconds since the Kindle started
    if [ "$link" = "$USB_LINK" ]; then set -- "link=cable"; else set -- "link=wifi" "wifi=${network:-$name}" "waiting=$waiting"; fi
    button=""; [ -e "$RUN/button-off" ] && button=off
    tell on "address=$address" "$@" "laptops=$count" "ends=$ends" "minutes=$((IDLE_SECONDS / 60))" "until=$(cat "$RUN/end")" "button=$button"
}

monitor() {
    trap '' HUP
    address="$(cat "$RUN/address")"; link="$(cat "$RUN/link")"
    quiet_since="$(uptime_seconds)"; logins_before=""
    # network: the name of the Wi-Fi it was turned on in. lost: since when it is gone. waiting: until when it is waited for, once the page should say so
    name=""; network=""; lost=""; waiting=""
    [ "$link" = "$USB_LINK" ] || { name="$(wifi_name)"; network="$name"; }
    tell_on
    echo $$ > "$RUN/monitor.pid"
    missing=0; locked=""; awake_since="$(uptime_seconds)"
    while :; do
        reason=""; hint=""
        if is_locked; then locked=1
        elif [ $(($(uptime_seconds) - awake_since)) -ge "$AWAKE_SECONDS" ]; then
            keep_awake || log "the Kindle could not be kept awake"
            awake_since="$(uptime_seconds)"
        fi
        now="$(link_address "$link")"
        if [ "$link" = "$USB_LINK" ] && [ "$now" != "$address" ] && [ -e "$ROOT/sys/class/net/$link" ]; then
            set_cable_address; now="$(link_address "$link")"        # volumd may give it another one when the cable is plugged in
        fi
        if [ -n "$now" ]; then missing=0; else missing=$((missing + 1)); fi
        if [ "$link" != "$USB_LINK" ]; then
            name="$(wifi_name)"
            if [ -z "$now" ]; then
                [ -n "$lost" ] || { touch "$RUN/waiting"; lost="$(uptime_seconds)"; log "the Wi-Fi is gone"; }
                [ $missing -ge 2 ] && waiting=$((lost + WIFI_WAIT_SECONDS))             # not for a single look
            elif [ -n "$lost" ] && [ "$now" = "$address" ] && [ -n "$name" ] && [ "$name" = "$network" ]; then
                lost=""; waiting=""; rm -f "$RUN/waiting"; log "the same Wi-Fi is back"
            elif [ -z "$lost" ] && [ -z "$network" ]; then network="$name"; fi          # the name can come a moment after the address
        fi
        forget_unused
        [ -n "$(our_asking)" ] || { log "the part for new laptops had stopped"; start_asking "$address"; }
        tell_on
        if [ -e "$RUN/stop" ]; then reason=asked
        elif [ -n "$locked" ]; then reason="The Kindle was locked."
        elif past_end; then reason="$(limit_reason)"
        elif ! part_runs watcher; then reason="A part of Remote had stopped by itself."
        elif drive_mode; then reason="The cable was connected to a computer."
        elif [ -n "$now" ] && [ "$now" != "$address" ]; then reason="The Wi-Fi address changed."; hint="Turn it on again to use the new one."
        elif [ $missing -ge 2 ] && [ "$link" = "$USB_LINK" ]; then reason="The network over the cable stopped."
        elif [ -n "$network" ] && [ -n "$name" ] && [ "$name" != "$network" ]; then reason="The Kindle joined another Wi-Fi."; hint="Turn it on again to use the new one."
        elif [ $missing -ge 2 ] && [ -z "$network" ]; then reason="Wi-Fi was lost."                 # its name was never known, so the same one could not be told from another
        elif [ -n "$lost" ] && [ $(($(uptime_seconds) - lost)) -ge "$WIFI_WAIT_SECONDS" ]; then reason="Wi-Fi was lost."; hint="It did not come back in time."
        elif ! our_sshd | grep -qx "$(listener)"; then reason="The SSH server stopped by itself."
        elif [ $(($(uptime_seconds) - quiet_since)) -ge "$IDLE_SECONDS" ]; then reason="No laptop was connected for $((IDLE_SECONDS / 60)) minutes."
        fi
        if [ -n "$reason" ]; then
            touch "$RUN/closing"
            log "turning off: $reason"
            tell stopping
            [ "$reason" = asked ] && reason=""
            close_up off "$reason" "$hint"
            exit
        fi
        n=0
        while [ $n -lt "$POLL_SECONDS" ] && [ ! -e "$RUN/stop" ] && ! past_end; do
            sleep 1; n=$((n + 1))
            is_locked && { locked=1; break; }                       # each second: one round can take the Kindle a few
        done
    done
}

# --- The watcher: closes Remote if the monitor cannot ------------------------------------------------------------------------

LATE=10                                          # seconds after the end in which the monitor may start to close
CLOSING=40                                       # seconds the monitor may take for it: the cable needs about 15
needed() {  # has the monitor failed? Says why in $reason
    reason=""
    [ "$(cat "$RUN/watcher.pid" 2>/dev/null)" = $$ ] || return 2                   # Remote is off, or was turned on anew
    [ -e "$RUN/closing" ] && closing_since="${closing_since:-$(uptime_seconds)}"
    if ! is_active; then reason="Remote had stopped by itself."; past_end && reason="$(limit_reason)"
    elif [ -n "$closing_since" ]; then [ $(($(uptime_seconds) - closing_since)) -lt $CLOSING ] || reason="Remote was stuck while turning off."
    elif [ "$(seconds_past_end)" -ge $LATE ]; then reason="$(limit_reason)"
    fi
    [ -n "$reason" ]
}
watcher() {
    trap '' HUP
    echo $$ > "$RUN/watcher.pid"
    closing_since=""
    while :; do
        sleep 2
        needed; case $? in 1) continue ;; 2) exit ;; esac
        # While somebody turns Remote on or off, that one closes it. If it cannot, its lock is free afterwards.
        take_lock 3 || continue
        needed; case $? in 1) release_lock; continue ;; 2) release_lock; exit ;; esac
        grep -q '^stuck=' "$STATE" 2>/dev/null && { release_lock; exit; }           # the page says so, and offers to try again
        log "the watcher turns it off: $reason"
        if is_active; then kill -KILL "$(cat "$RUN/monitor.pid")"; fi
        tell stopping
        close_up off "$reason"
        release_lock; exit
    done
}

# --- Start -------------------------------------------------------------------------------------------------------------

# Two quick taps must not run at the same time. The lock is a link whose target is not a file but the name of its holder: process number
# and start time. It appears together with that name, in one step, and needs no space in /tmp.
# A holder that died left it behind. Whoever then makes the link "$LOCK.after.<dead holder>" has the lock, and only one can.
who() { s="$(sed 's/.*) //' "/proc/$1/stat" 2>/dev/null | cut -d' ' -f20)"; [ -n "$s" ] && echo "$1-$s"; }
target() { ls -l "$1" 2>/dev/null | sed -n 's/.* -> //p'; }
holder() {  # the last one in the chain in $last, the first in $root, and the links after the first in $chain
    root="$(target "$LOCK")"; last="$root"; chain=""
    while [ -n "$last" ]; do next="$(target "$LOCK.after.$last")"; [ -n "$next" ] || break; chain="$chain $LOCK.after.$last"; last="$next"; done
}
lost() {  # somebody else was faster: look again. Or nothing can be made there: a few tries, then no more
    if ln -s "$me" "$LOCK.try.$$" 2>/dev/null; then
        rm -f "$LOCK.try.$$"; races=$((races + 1)); [ $races -le 100 ] || return 1
    else broken=$((broken + 1)); [ $broken -le 3 ] || return 2; fi
}
take_lock() {  # take_lock <seconds to wait>. 1: somebody has it. 2: it cannot be made
    me="$(who $$)"; [ -n "$me" ] || return 2
    n=0; races=0; broken=0
    while :; do
        holder
        if [ "$last" = "$me" ]; then return 0
        elif [ -z "$last" ]; then
            ln -s "$me" "$LOCK" 2>/dev/null && return 0
            lost || return $?
        elif [ "$(who "${last%-*}")" != "$last" ]; then
            if ln -s "$me" "$LOCK.after.$last" 2>/dev/null; then
                [ "$(target "$LOCK")" = "$root" ] && return 0
                rm -f "$LOCK.after.$last"                             # it was given back meanwhile: begin again
            fi
            lost || return $?
        else
            n=$((n + 1)); [ $n -gt "$1" ] && return 1
            sleep 1
        fi
    done
}
release_lock() {  # only one's own. The first link goes first, see take_lock
    holder
    [ -n "$last" ] && [ "$last" = "$(who $$)" ] && rm -f "$LOCK" $chain
}

case "$1" in
    on | off | monitor | watcher) ;;
    status) if is_active; then echo on; else echo off; fi; exit ;;
    wifi) . "$FROM/device.conf"; wifi_name; exit ;;
    decide) decide "$2" "$3" "$4"; exit ;;
    once) once "$2" ;;
    login) login ;;
    remove) remove_laptop "$2"; exit ;;
    answer) terminal_answer "$2"; exit ;;
    *) echo "usage: connect.sh on [cable] | off | status | answer"; exit 2 ;;
esac

if [ "$0" != "$RUN/connect.sh" ]; then
    # First part: go on from the copy in /tmp. Never replace the copy while the monitor is using it.
    cd / || exit 1
    take_lock 20
    case $? in 1) exit 1 ;; 2) tell problem "reason=/tmp cannot be written. It may be full." "hint=$RESTART_HINT"; exit 1 ;; esac
    # An older Remote, still on or crashed, puts back the number in this file. It has to be 0, or the power button stays blocked.
    [ -e "$RUN/sleep-before" ] && echo 0 > "$RUN/sleep-before.new" && mv "$RUN/sleep-before.new" "$RUN/sleep-before"
    if ! is_active; then
        if [ -f "$RUN/connect.sh" ]; then                                       # left behind by a crash
            [ "$1" = off ] && exec sh "$RUN/connect.sh" off
            INKTOP_THEN_ON=1 sh "$RUN/connect.sh" off || { release_lock; exit 1; }
        fi
        if [ "$1" = off ]; then grep -qx state=off "$STATE" 2>/dev/null || tell off; release_lock; exit 0; fi         # keep the reason
        rm -rf "$RUN"
        ( umask 077; mkdir "$RUN" ) && cp "$FROM/connect.sh" "$FROM/device.conf" "$RUN/" && mkdir "$RUN/ui" &&
            ( [ -d "$FROM/ui" ] && cd "$FROM/ui" || cd "$FROM"; cp ask.lua approve.lua ui.lua style.lua "$RUN/ui/" ) ||
            { tell problem "reason=Its files could not be copied to /tmp. It may be full." "hint=$RESTART_HINT"; rm -rf "$RUN"; release_lock; exit 1; }
    fi
    exec sh "$RUN/connect.sh" "$@"
fi

. "$RUN/device.conf"
[ "$1" = monitor ] && monitor
[ "$1" = watcher ] && watcher
trap release_lock EXIT
if is_active; then
    [ "$1" = on ] || ask_off
elif [ "$1" = off ]; then
    reason="Remote had stopped by itself."; grep -q '^stuck=' "$STATE" 2>/dev/null && reason=""
    close_up off "$reason" "What was left of it is cleaned up."
else
    turn_on "$2"
fi
