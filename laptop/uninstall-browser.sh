#!/bin/sh
# Removes the light browser from a Kindle plugged in as a USB drive. Saved pictures stay; it asks about the saved links.
# Usage: ./uninstall-browser.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
ask "Is Web closed on the Kindle?" || stop "Nothing was removed."
uninstall_part browser
if [ -f "$DRIVE/inktop/links.txt" ]; then
    if ask "Also remove the saved links?"; then rm -f "${DRIVE:?}/inktop/links.txt"; else echo "Links kept in inktop/links.txt."; fi
fi
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "The light browser is removed. The tile Browser opens Amazon's again."
