#!/bin/sh
# Removes Files and the Gallery from a Kindle plugged in as a USB drive. Your files, pictures and own actions stay.
# Usage: ./uninstall-files.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
ask "Are Files and Gallery closed on the Kindle?" || stop "Nothing was removed."
uninstall_part files
[ -d "$DRIVE/inktop/actions" ] && echo "Your own actions are kept in inktop/actions."
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "Files and Gallery are removed."
