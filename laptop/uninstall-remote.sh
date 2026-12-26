#!/bin/sh
# Removes Remote from a Kindle plugged in as a USB drive. Asks before removing the laptops' keys.
# Usage: ./uninstall-remote.sh /path/to/the/Kindle/drive

DRIVE="$1"
[ -d "$DRIVE/documents" ] && [ -d "$DRIVE/system" ] || { echo "Usage: $0 /path/to/the/Kindle/drive"; exit 1; }
ask() { printf '%s [y/N] ' "$1"; read -r answer; [ "$answer" = y ] || [ "$answer" = Y ]; }

ask "Is Remote off? If not, eject, unplug, tap Remote on the Kindle, and come back." || { echo "Nothing was removed."; exit 1; }
rm -f "$DRIVE/documents/Connect.sh" "$DRIVE/inktop/connect.sh" "$DRIVE/inktop/device.conf" "$DRIVE/inktop/connect.log" || exit 1
if [ -d "$DRIVE/inktop/keys" ]; then
    if ask "Also remove the list of laptops and the Kindle's own key?"; then
        rm -f "$DRIVE/inktop/keys/authorized_keys" "$DRIVE/inktop/keys/dropbear_ed25519_host_key" || exit 1
        rmdir "$DRIVE/inktop/keys"
        echo "Keys removed. On each laptop, ~/.ssh/inktop* can be deleted too."
    else
        echo "Keys kept in inktop/keys."
    fi
fi
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "Remote is removed."
