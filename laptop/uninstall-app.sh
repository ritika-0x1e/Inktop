#!/bin/sh
# Removes one of the apps or games in apps/ from a Kindle plugged in as a USB drive. What was made with it stays.
# Usage: ./uninstall-app.sh <name> /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
USAGE="Usage: $0 <name> /path/to/the/Kindle/drive"
[ $# = 2 ] || stop "$USAGE"
case "$1" in ""|*[!a-z0-9-]*) stop "$USAGE" ;; esac
[ ! -f "$REPO/kindle/inktop/parts/$1.txt" ] || stop "$1 is a part of Inktop. It has an uninstall script of its own."
check_drive "$2"
installed "$1" || stop "$1 is not on the Kindle."
name="$(sed -n 's/^name=//p' "$DRIVE/inktop/apps/$1.app" 2>/dev/null)"
ask "Is ${name:-$1} closed on the Kindle?" || stop "Nothing was removed."
uninstall_part "$1"
if [ "$1" = draw ]; then
    [ -d "$DRIVE/inktop/drawings" ] && echo "Your drawings are kept in inktop/drawings, with their strokes. Installing Draw again shows them."
    for folder in "$DRIVE"/[Pp]ictures/[Dd]rawings; do [ -d "$folder" ] && echo "Their pictures are kept in pictures/Drawings."; done
fi
rmdir "$DRIVE/inktop" 2>/dev/null
sync
echo "${name:-$1} is removed."
