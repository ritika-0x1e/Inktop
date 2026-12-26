#!/bin/sh
# Adds this laptop to the Kindle. Run once, with the Kindle plugged in as a USB drive.
# Until the approve popup exists, this is how a laptop gets permission.
# Usage: ./add-laptop.sh /path/to/the/Kindle/drive

DRIVE="$1"
KEY="${INKTOP_KEY:-$HOME/.ssh/inktop}"
[ -d "$DRIVE/documents" ] && [ -d "$DRIVE/system" ] || { echo "Usage: $0 /path/to/the/Kindle/drive"; exit 1; }

if [ ! -f "$KEY" ]; then
    mkdir -p "$(dirname "$KEY")"
    ssh-keygen -q -t ed25519 -N "" -C "inktop" -f "$KEY" || exit 1
fi
DIR="$DRIVE/inktop/ssh/settings/SSH"
mkdir -p "$DIR"
if grep -qxF "$(cat "$KEY.pub")" "$DIR/authorized_keys" 2>/dev/null; then
    echo "This laptop is already on the Kindle."
else
    cat "$KEY.pub" >> "$DIR/authorized_keys" && sync && echo "This laptop can now connect."
fi
