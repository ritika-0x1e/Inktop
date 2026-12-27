#!/bin/sh
# Copies Files, its first actions and the Gallery to a Kindle plugged in as a USB drive. Needs the home. Run it again to update.
# Usage: ./install-files.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
needs_koreader
needs_home
install_part files
sync
echo "Files and Gallery are on the Kindle. Next: eject and unplug it. Their tiles are on the home; your own actions go in inktop/actions."
