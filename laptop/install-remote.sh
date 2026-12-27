#!/bin/sh
# Copies Remote to a Kindle plugged in as a USB drive. Run it again to update; the allowed laptops, keys and log are kept.
# Usage: ./install-remote.sh /path/to/the/Kindle/drive

. "$(dirname "$0")/parts.sh"
check_drive "$1"
check_tools
FROM="$REPO/kindle"

mkdir -p "$DRIVE/inktop/ui" || exit 1
for f in inktop/connect.sh inktop/tools.sh inktop/device.conf inktop/ui/open.sh inktop/ui/ui.lua inktop/ui/style.lua inktop/ui/remote.lua \
    inktop/ui/ask.lua inktop/ui/answers.lua inktop/ui/approve.lua documents/Connect.sh; do
    cp "$FROM/$f" "$DRIVE/$f" && cmp -s "$FROM/$f" "$DRIVE/$f" || { echo "Could not copy $f"; exit 1; }
done
install_tools
sync
echo "Remote is on the Kindle, and off. Next: eject and unplug it, open Remote in the library, and turn it on."
