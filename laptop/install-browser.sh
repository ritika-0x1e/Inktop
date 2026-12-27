#!/bin/sh
# Copies the light browser to a Kindle plugged in as a USB drive. Needs the home. Run it again to update.
# Usage: ./install-browser.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
needs_koreader
needs_home
install_part browser
sync
echo "The light browser is on the Kindle. Next: eject and unplug it. The tile Browser on the home opens it; its menu can hand a page to Amazon's browser."
