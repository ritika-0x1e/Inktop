#!/bin/sh
# Copies saved commands to a Kindle plugged in as a USB drive. Needs the home. Run it again to update.
# Usage: ./install-commands.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
needs_koreader
needs_home
install_part commands
sync
echo "Commands are on the Kindle. Next: eject and unplug it. Open them in System, Commands; your own scripts go in inktop/commands."
