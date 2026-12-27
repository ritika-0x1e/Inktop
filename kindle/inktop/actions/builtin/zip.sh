#!/bin/sh
# Name: Zip
# For: file, folder
# Select: many
# Writes: beside
here="${1%/*}"; name="$(basename "$1")"
[ -d "$1" ] || name="$(echo "$name" | sed 's/\(.\)\.[^.]*$/\1/')"
[ $# -gt 1 ] && name="${here##*/}"
to="$here/$name.zip"; n=2
while [ -e "$to" ]; do to="$here/$name $n.zip"; n=$((n + 1)); done
"$INKTOP_RUN/luajit" "$INKTOP_RUN/may-write.lua" "$to" || exit 1
exec "$INKTOP_RUN/luajit" "$INKTOP_RUN/zip.lua" "$to" "$@"
