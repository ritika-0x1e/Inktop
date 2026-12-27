#!/bin/sh
# Opens a terminal on the Kindle, over Wi-Fi or the USB cable. Open Remote on the Kindle first and turn it on; it shows the command.
#   ./connect.sh 192.0.2.10            connect, and remember the address
#   ./connect.sh cable                 connect over the USB cable (Linux with NetworkManager)
#   ./connect.sh                       connect as the last time
#   ./connect.sh 192.0.2.10 free -m    run one command there. The address can be left out here too
# The first time, the Kindle asks whether this laptop is allowed. Both show a code to compare.
# After that, scp works with the same settings. The -O is needed: the Kindle has no sftp, which newer versions of scp use without it.
#   scp -O -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/
# For plain "ssh inktop-kindle", put this line at the top of ~/.ssh/config:
#   Include ~/.ssh/inktop_config

HERE="$(cd "$(dirname "$0")" && pwd)"
SSH_DIR="$HOME/.ssh"
KEY="${INKTOP_KEY:-$SSH_DIR/inktop}"
CONFIG="$SSH_DIR/inktop_config"
KNOWN="$SSH_DIR/inktop_known_hosts"
PORT="${INKTOP_PORT:-2022}"                      # these four are the same as in kindle/inktop/device.conf
ASK_PORT="${INKTOP_ASK_PORT:-2023}"
CABLE_KINDLE="${INKTOP_CABLE_KINDLE:-192.168.15.244}"
CABLE_LAPTOP=192.168.15.201
CABLE_PROFILE=inktop                             # the name of the network in NetworkManager
NET="${INKTOP_NET:-/sys/class/net}"              # tests put a stand-in here

if [ "$1" = cable ]; then
    ADDRESS="$CABLE_KINDLE"; shift
elif echo "$1" | grep -qE '^([0-9]{1,3}\.){3}[0-9]{1,3}$'; then
    ADDRESS="$1"; shift
else
    ADDRESS="$(sed -n 's/^ *HostName //p' "$CONFIG" 2>/dev/null)"
    [ -n "$ADDRESS" ] || { echo "Usage: $0 <address shown on the Kindle, or the word cable>"; exit 1; }
fi

find_kindle() {  # the network interface that is a Kindle on the cable: Amazon's driver gives our end this hardware address
    for i in "$NET"/*; do
        [ "$(cat "$i/address" 2>/dev/null)" = ee:49:00:00:00:00 ] && { basename "$i"; return 0; }
    done
    return 1
}

use_cable() {
    command -v nmcli > /dev/null || { echo "The cable needs NetworkManager for now. Without it, give the Kindle's interface the address $CABLE_LAPTOP/24."; exit 1; }
    n=0
    until CARD="$(find_kindle)"; do
        [ $n = 0 ] && echo "Looking for the Kindle on the USB cable..."
        n=$((n + 1)); [ $n -gt 20 ] && { echo "Not found. Is Remote on, over the USB cable, and is the cable in?"; exit 1; }
        sleep 1
    done
    # Only for this user: a network for all users of the computer needs an administrator.
    nmcli -t -f NAME connection show | grep -qx "$CABLE_PROFILE" ||
        nmcli connection add type ethernet con-name "$CABLE_PROFILE" ifname "*" connection.permissions "user:$(id -un)" connection.autoconnect no ipv4.method manual \
            ipv4.addresses "$CABLE_LAPTOP/24" ipv4.never-default yes ipv6.method disabled > /dev/null || exit 1
    nmcli connection up "$CABLE_PROFILE" ifname "$CARD" > /dev/null || { echo "The laptop could not use the cable's network."; exit 1; }
}
[ "$ADDRESS" = "$CABLE_KINDLE" ] && use_cable

if [ ! -f "$KEY" ]; then
    ( umask 077; mkdir -p "$(dirname "$KEY")" )
    ssh-keygen -q -t ed25519 -N "" -C "inktop" -f "$KEY" || exit 1
fi

# HostKeyAlias: the Kindle's key is kept under one name, so another device at this address is refused.
( umask 077; cat > "$CONFIG" ) <<C || exit 1
# Written by Inktop's connect.sh each time it runs.
Host inktop inktop-kindle
    HostName $ADDRESS
    Port $PORT
    User ${INKTOP_USER:-root}
    IdentityFile "$KEY"
    IdentitiesOnly yes
    IdentityAgent none
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    HostKeyAlias inktop-kindle
    HostKeyAlgorithms ssh-ed25519
    UserKnownHostsFile "$KNOWN"
    GlobalKnownHostsFile /dev/null
    StrictHostKeyChecking yes
    ConnectTimeout 10
    ServerAliveInterval 5
    ServerAliveCountMax 3
C

ask() { bash "$HERE/ask.sh" "$ADDRESS" "$ASK_PORT" "$KEY" "$KNOWN"; }
connect() {  # ssh's own messages go to a file first, to see whether it was refused
    ssh -E "$MESSAGES" -F "$CONFIG" inktop "$@"; result=$?
}

MESSAGES="$(mktemp)" || exit 1
trap 'rm -f "$MESSAGES"' EXIT
asked=""
[ -s "$KNOWN" ] || { ask || exit 1; asked=1; }
connect "$@"
if [ $result = 255 ] && [ -z "$asked" ] && grep -q "Permission denied" "$MESSAGES"; then
    ask || exit 1
    : > "$MESSAGES"
    connect "$@"
fi
cat "$MESSAGES" >&2
if grep -q "IDENTIFICATION HAS CHANGED" "$MESSAGES"; then
    echo "This is not the Kindle this laptop knows. If you removed Remote's keys from it yourself, delete $KNOWN and run this again." >&2
fi
if grep -qE "not responding|Connection timed out|No route to host|Network is unreachable|Broken pipe" "$MESSAGES"; then
    echo "The Kindle can't be reached at $ADDRESS. Check that Remote is on, and this laptop is on the same Wi-Fi as the Kindle." >&2
    echo "The address changes with the network: use the one Remote shows now." >&2
fi
exit $result
