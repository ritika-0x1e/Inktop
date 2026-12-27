#!/bin/sh
# Name: Save picture from this link
# For: text
# Writes: beside
# A text file with a link in it, sent from the phone or laptop. The picture is saved next to it.
link="$(head -c 20000 "$1" | grep -o 'https\{0,1\}://[^[:space:]"<>]*' | head -n 1)"
[ -n "$link" ] || { echo "There is no link in ${1##*/}."; exit 1; }
exec "$INKTOP_RUN/luajit" "$INKTOP_RUN/save-link.lua" "${1%/*}" "$link"
