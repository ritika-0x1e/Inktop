#!/bin/sh
# Removes Remote from a Kindle plugged in as a USB drive. Asks before removing the list of allowed laptops.
# Usage: ./uninstall-remote.sh /path/to/the/Kindle/drive

DRIVE="$1"
[ -d "$DRIVE/documents" ] && [ -d "$DRIVE/system" ] || { echo "Usage: $0 /path/to/the/Kindle/drive"; exit 1; }
ask() { printf '%s [y/N] ' "$1"; read -r answer; [ "$answer" = y ] || [ "$answer" = Y ]; }

ask "Is Remote off? If not, eject, unplug, open Remote on the Kindle, tap Turn off, and come back." || { echo "Nothing was removed."; exit 1; }
for f in documents/Connect.sh inktop/connect.sh inktop/connect.log inktop/ui/open.sh inktop/ui/remote.lua inktop/ui/ask.lua inktop/ui/approve.lua; do
    rm -f "${DRIVE:?}/${f:?}" || exit 1
done
if ! ls "$DRIVE"/inktop/parts/*.txt > /dev/null 2>&1; then         # otherwise the home and other parts still use these
    for f in inktop/device.conf inktop/ui/ui.lua inktop/ui/style.lua; do rm -f "${DRIVE:?}/${f:?}" || exit 1; done
fi
for item in "Kindle Check" "Remote Check" "Window Test" "Dark Mode Test" "Typing Test" "Full Refresh Test"; do        # our checks, if they were used
    f="documents/$item.sh"
    if [ -f "$DRIVE/$f" ] && grep -qx "# Author: inktop" "$DRIVE/$f"; then rm -f "${DRIVE:?}/${f:?}" || exit 1; fi
done
rm -f "${DRIVE:?}/inktop/check.txt" "${DRIVE:?}/inktop/check-remote.txt" "${DRIVE:?}/inktop/ui/window-test.lua"
rmdir "$DRIVE/inktop/ui" 2>/dev/null
if [ -d "$DRIVE/inktop/keys" ]; then
    if ask "Also remove the list of laptops and the Kindle's own key?"; then
        rm -f "$DRIVE/inktop/keys/authorized_keys" "$DRIVE/inktop/keys/dropbear_ed25519_host_key" || exit 1
        rmdir "$DRIVE/inktop/keys"
        echo "Keys removed. On each laptop, ~/.ssh/inktop* can be deleted too, and the cable's network: nmcli connection delete inktop"
    else
        echo "Keys kept in inktop/keys."
    fi
fi
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "Remote is removed."
