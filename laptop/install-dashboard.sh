#!/bin/sh
# Copies the dashboard, a picture so far, to a Kindle plugged in as a USB drive. Needs the home. Run it again to update.
# Usage: ./install-dashboard.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
needs_koreader
needs_home
install_part dashboard
sync
echo "The dashboard is on the Kindle. Next: eject and unplug it, then System, Dashboard. Nothing is put on the lock screen."
