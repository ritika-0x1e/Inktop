#!/bin/sh
# Name: Set as wallpaper
# For: image
IK="${INKTOP_HOME:-/mnt/us/inktop}"; TMP="${INKTOP_TMP:-/tmp}"
name="${1##*/}"
mkdir -p "$IK/wallpapers" || exit 1
if [ "$1" != "$IK/wallpapers/$name" ] && ! cmp -s "$1" "$IK/wallpapers/$name"; then
    n=2; base="${name%.*}"; end="${name##*.}"
    while [ -e "$IK/wallpapers/$name" ]; do name="$base $n.$end"; n=$((n + 1)); done        # never over another picture
    cp -p "$1" "$IK/wallpapers/$name" || { rm -f "$IK/wallpapers/$name"; echo "The picture could not be copied. Is the drive full?"; exit 1; }
fi
conf="$IK/settings.conf"
{ grep -v '^wallpaper=' "$conf" 2>/dev/null; printf 'wallpaper=%s\n' "$name"; } > "$conf.new" && mv "$conf.new" "$conf" || { echo "The setting could not be saved."; exit 1; }
[ -p "$TMP/inktop-home/events" ] && echo reload 1<> "$TMP/inktop-home/events"
echo "$name is the wallpaper"
