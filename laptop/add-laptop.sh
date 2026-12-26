#!/bin/sh
# Lets this laptop use Remote. Run once, with the Kindle plugged in as a USB drive.
# Until the approval popup exists, this is how a laptop gets permission.
# Usage: ./add-laptop.sh /path/to/the/Kindle/drive

DRIVE="$1"
KEY="${INKTOP_KEY:-$HOME/.ssh/inktop}"
[ -d "$DRIVE/documents" ] && [ -d "$DRIVE/system" ] || { echo "Usage: $0 /path/to/the/Kindle/drive"; exit 1; }

if [ ! -f "$KEY" ]; then
    ( umask 077; mkdir -p "$(dirname "$KEY")" )
    ssh-keygen -q -t ed25519 -N "" -C "inktop" -f "$KEY" || exit 1
fi
PUBLIC="$(cat "$KEY.pub")" && [ -n "$PUBLIC" ] || { echo "Could not read $KEY.pub"; exit 1; }
LIST="$DRIVE/inktop/keys/authorized_keys"
mkdir -p "$DRIVE/inktop/keys" || exit 1
if grep -qxF "$PUBLIC" "$LIST" 2>/dev/null; then
    echo "This laptop is already on the Kindle."
    exit 0
fi
# A list edited by hand may lack its last line break. Without it two keys would run together.
[ -s "$LIST" ] && [ -n "$(tail -c 1 "$LIST")" ] && echo >> "$LIST"
echo "$PUBLIC" >> "$LIST" && sync && grep -qxF "$PUBLIC" "$LIST" || { echo "The key could not be written."; exit 1; }
echo "This laptop can connect the next time Remote is turned on."
