#!/bin/sh
# Removes Inktop's home from a Kindle plugged in as a USB drive. Remote and your own app files stay; it asks about settings and wallpapers.
# Usage: ./uninstall-home.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
for list in "$DRIVE"/inktop/parts/*.txt; do
    case "${list##*/}" in home.txt|"*.txt") ;; *) echo "Note: ${list##*/} is still installed. It opens from the home, so uninstall it as well." ;; esac
done
ask "Is the home closed? If not, eject, unplug, tap Kindle home, or restart the Kindle, and come back." || stop "Nothing was removed."
uninstall_part home
old_items
rm -f "${DRIVE:?}/inktop/home.log" "${DRIVE:?}/inktop/home.log.new"
if [ -f "$DRIVE/inktop/settings.conf" ]; then
    if ask "Also remove the settings, with the place for the weather and the list of folders you made at the top?"; then
        rm -f "${DRIVE:?}/inktop/settings.conf" "${DRIVE:?}/inktop/state/made-folders"          # the list only: the folders themselves stay
        rmdir "$DRIVE/inktop/state" 2>/dev/null
    else echo "Settings kept in inktop/settings.conf."; fi
fi
if [ -d "$DRIVE/inktop/wallpapers" ]; then
    if ask "Also remove all wallpapers in inktop/wallpapers?"; then rm -rf "${DRIVE:?}/inktop/wallpapers"; else echo "Wallpapers kept in inktop/wallpapers."; fi
fi
[ -d "$DRIVE/inktop/apps" ] && echo "Your own app files are kept in inktop/apps."
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "The home is removed."
