#!/bin/sh
# Opens a terminal on the Kindle over Wi-Fi. Tap Remote on the Kindle first; it shows the address.
#   ./connect.sh 192.0.2.10            connect, and remember the address
#   ./connect.sh                       connect to the last address
#   ./connect.sh 192.0.2.10 free -m    run one command there. The address can be left out here too
# After that, scp and sftp work with the same settings:
#   scp -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/
#   sftp -F ~/.ssh/inktop_config inktop
# For plain "ssh inktop-kindle", put this line at the top of ~/.ssh/config:
#   Include ~/.ssh/inktop_config

SSH_DIR="$HOME/.ssh"
KEY="${INKTOP_KEY:-$SSH_DIR/inktop}"
CONFIG="$SSH_DIR/inktop_config"
PORT="${INKTOP_PORT:-2022}"                      # the same as in kindle/inktop/device.conf

[ -f "$KEY" ] || { echo "No Kindle key at $KEY. Run add-laptop.sh first."; exit 1; }

if echo "$1" | grep -qE '^([0-9]{1,3}\.){3}[0-9]{1,3}$'; then
    ADDRESS="$1"; shift
else
    ADDRESS="$(sed -n 's/^ *HostName //p' "$CONFIG" 2>/dev/null)"
    [ -n "$ADDRESS" ] || { echo "Usage: $0 <address shown on the Kindle>"; exit 1; }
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
    UserKnownHostsFile "$SSH_DIR/inktop_known_hosts"
    GlobalKnownHostsFile /dev/null
    StrictHostKeyChecking ask
    ConnectTimeout 10
    ServerAliveInterval 15
C

[ -s "$SSH_DIR/inktop_known_hosts" ] ||
    echo "First connection: say yes only if the SHA256 code below is the same as on the Kindle."
exec ssh -F "$CONFIG" inktop "$@"
