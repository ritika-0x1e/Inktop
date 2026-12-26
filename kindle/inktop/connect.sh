#!/bin/sh
# Switches the USB cable between drive mode and a private network with SSH.
# Usage: connect.sh on | off | toggle | status
#
# Nothing here is permanent: a restart always brings back the normal USB drive.
# SSH accepts keys only, and listens only on the cable's own address.

BASE="${INKTOP_BASE:-/mnt/us}"
RUN="${INKTOP_RUN:-/tmp}"
SYSNET="${INKTOP_SYSNET:-/sys/class/net}"
MODULES="${INKTOP_MODULES:-/lib/modules}"

HOME_DIR="$BASE/inktop"
LOG="$HOME_DIR/connect.log"
SSH_ROOT="$HOME_DIR/ssh"                         # KOReader's dropbear reads settings/SSH/authorized_keys from here
KEYS="$SSH_ROOT/settings/SSH/authorized_keys"
HOST_KEY="$SSH_ROOT/host_key"
DROPBEAR="$BASE/koreader/dropbear"
PID_FILE="$RUN/inktop-ssh.pid"
TIMER_FILE="$RUN/inktop-timer.pid"

KINDLE_IP=192.168.15.244
PORT=22
IDLE_SECONDS="${INKTOP_IDLE_SECONDS:-1800}"         # switch back after this long with nobody connected

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

say() {
    eips -c
    row=4
    for line in "$@"; do eips 2 "$row" "$line"; row=$((row + 2)); done
} > /dev/null 2>&1

fail() { log "FAILED: $1"; say "Connect did not start." "$1" "${2:-}"; exit 1; }

ssh_running() {
    [ -f "$PID_FILE" ] && [ -d "/proc/$(cat "$PID_FILE")" ] &&
        tr '\0' ' ' < "/proc/$(cat "$PID_FILE")/cmdline" | grep -q dropbear
}
network_mode() { lsmod | grep -q '^g_ether'; }
is_on() { network_mode || ssh_running; }
someone_connected() { netstat -tn 2>/dev/null | grep "$KINDLE_IP:$PORT " | grep -q ESTABLISHED; }

nudge_usb() {
    # volumd changes the USB driver only after it sees the cable go away.
    lipc-send-event -r 3 -d 2 com.lab126.hal usbUnconfigured
    sleep 2
    lipc-send-event -r 3 -d 2 com.lab126.hal usbPlugOut
    sleep 2
}

firewall() {  # -I to open, -D to close
    iptables "$1" INPUT -i usb0 -p tcp --dport "$PORT" -j ACCEPT
    iptables "$1" OUTPUT -o usb0 -p tcp --sport "$PORT" -j ACCEPT
}

stop_ssh() {
    if ssh_running; then kill "$(cat "$PID_FILE")"; fi
    rm -f "$PID_FILE"
    firewall -D 2>/dev/null
}

stop_timer() {
    if [ -f "$TIMER_FILE" ]; then
        old="$(cat "$TIMER_FILE")"
        rm -f "$TIMER_FILE"
        [ "$old" != "$$" ] && kill "$old" 2>/dev/null
    fi
}

turn_off() {
    log "turning off"
    stop_timer
    stop_ssh
    ifconfig usb0 down 2>/dev/null
    lipc-set-prop -i -- com.lab126.volumd useUsbForNetwork 0
    nudge_usb
    if network_mode; then
        log "still in network mode"
        say "Connect is off." "Unplug the cable and plug it in again" "to get the USB drive back."
    else
        log "off"
        say "Connect is off." "The cable is a normal USB drive again."
    fi
}

turn_on() {
    [ "$(id -u)" = 0 ] || [ -n "$INKTOP_TEST" ] || fail "It needs to run as root."
    [ -n "$(find "$MODULES" -name 'g_ether*' 2>/dev/null)" ] || fail "This Kindle has no USB network driver (g_ether)."
    [ -f "$DROPBEAR" ] || fail "KOReader's SSH server was not found." "Install KOReader first."
    grep -q '^ssh-' "$KEYS" 2>/dev/null || fail "No laptop has been added yet." "See the Connect guide."

    log "turning on"
    say "Connect is starting..."
    lipc-set-prop -i -- com.lab126.volumd useUsbForNetwork 1 || fail "The Kindle refused to switch the cable."
    nudge_usb

    tries=0
    until [ -e "$SYSNET/usb0" ]; do
        tries=$((tries + 1))
        if [ "$tries" -gt 10 ]; then turn_off; fail "The USB network did not start." "The cable is a normal drive again."; fi
        sleep 1
    done
    if ! ifconfig usb0 "$KINDLE_IP" netmask 255.255.255.0 up; then
        turn_off; fail "The USB network has no address." "The cable is a normal drive again."
    fi

    firewall -I
    # -s: no passwords. The address keeps it off Wi-Fi.
    ( cd "$SSH_ROOT" && "$DROPBEAR" -R -r "$HOST_KEY" -s -p "$KINDLE_IP:$PORT" -P "$PID_FILE" ) >> "$LOG" 2>&1
    sleep 1
    if ! ssh_running; then turn_off; fail "The SSH server did not start." "Details are in inktop/connect.log"; fi

    setsid sh "$0" timer > /dev/null 2>&1 &
    log "on at $KINDLE_IP:$PORT"
    say "Connect is ON." "Plug in the cable, then run connect.sh" "on the laptop." "Tap Connect again to turn it off."
}

timer() {
    echo $$ > "$TIMER_FILE"
    while :; do
        sleep "$IDLE_SECONDS"
        ssh_running || network_mode || exit 0
        someone_connected || { log "nobody connected"; turn_off; exit 0; }
    done
}

mkdir -p "$HOME_DIR"
case "$1" in
    on)     is_on || turn_on ;;
    off)    turn_off ;;
    toggle) if is_on; then turn_off; else turn_on; fi ;;
    status) if is_on; then echo on; else echo off; fi ;;
    timer)  timer ;;
    *)      echo "usage: connect.sh on|off|toggle|status"; exit 2 ;;
esac
