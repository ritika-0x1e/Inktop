#!/bin/sh
# Removes the dashboard from a Kindle plugged in as a USB drive.
# Usage: ./uninstall-dashboard.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
uninstall_part dashboard
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "The dashboard is removed."
