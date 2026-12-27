#!/bin/sh
# Removes saved commands from a Kindle plugged in as a USB drive. Your own commands stay.
# Usage: ./uninstall-commands.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
ask "Is Commands closed on the Kindle?" || stop "Nothing was removed."
uninstall_part commands
[ -d "$DRIVE/inktop/commands" ] && echo "Your own commands are kept in inktop/commands."
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "Saved commands are removed."
