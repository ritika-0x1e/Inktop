#!/bin/sh
# Name: Network address
name="$(iwgetid -r 2>/dev/null)"
[ -n "$name" ] || { echo "Wi-Fi is not connected."; exit 0; }
echo "Wi-Fi: $name"
ifconfig 2>/dev/null | awk '/^[a-z]/ { card = $1 } /inet / { sub("addr:", "", $2); if ($2 !~ /^127/) { sub(":$", "", card); print card ": " $2 } }'
