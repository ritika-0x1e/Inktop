#!/bin/sh
# Name: Zip
# For: file, folder
# Select: many
here="${1%/*}"; name="$(basename "$1")"
[ -d "$1" ] || name="$(echo "$name" | sed 's/\(.\)\.[^.]*$/\1/')"
[ $# -gt 1 ] && name="${here##*/}"
to="$here/$name.zip"; n=2
while [ -e "$to" ]; do to="$here/$name $n.zip"; n=$((n + 1)); done
exec "$INKTOP_RUN/luajit" "$INKTOP_RUN/zip.lua" "$to" "$@"
