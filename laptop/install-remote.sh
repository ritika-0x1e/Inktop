#!/bin/sh
# Copies Remote to a Kindle plugged in as a USB drive. Run it again to update; keys and the log are kept.
# Usage: ./install-remote.sh /path/to/the/Kindle/drive

DRIVE="$1"
FROM="$(dirname "$0")/../kindle"
[ -d "$DRIVE/documents" ] && [ -d "$DRIVE/system" ] || { echo "Usage: $0 /path/to/the/Kindle/drive"; exit 1; }
[ -f "$DRIVE/koreader/dropbear" ] || { echo "KOReader is not on this Kindle. Remote uses its SSH server."; exit 1; }

mkdir -p "$DRIVE/inktop" || exit 1
for f in inktop/connect.sh inktop/device.conf documents/Connect.sh; do
    cp "$FROM/$f" "$DRIVE/$f" && cmp -s "$FROM/$f" "$DRIVE/$f" || { echo "Could not copy $f"; exit 1; }
done
sync
echo "Remote is on the Kindle, and off. Next: ./add-laptop.sh \"$DRIVE\""
