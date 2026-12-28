#!/bin/sh
# Copies one of the apps or games in apps/ to a Kindle plugged in as a USB drive. Needs the home. Run it again to update.
# Usage: ./install-app.sh <name> /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
USAGE="Usage: $0 <name> /path/to/the/Kindle/drive. The apps: $(all_apps | tr '\n' ' ')"
[ $# = 2 ] || stop "$USAGE"
app_folder "$1" > /dev/null || stop "There is no app \"$1\" with a list of its files. $USAGE"
check_app "$1"
check_drive "$2"
needs_koreader
needs_home
install_part "$1"
sync
echo "$(sed -n 's/^name=//p' "$DRIVE/inktop/apps/$1.app") is on the Kindle. Next: eject and unplug it. Its tile is on the home."
