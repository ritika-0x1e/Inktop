#!/bin/sh
# Name: Unzip here
# For: *.zip
# Writes: beside
# Always into a new folder with the zip file's name, so nothing is ever overwritten.
folder="${1%/*}/$(basename "$1" | sed 's/\.[^.]*$//')"
[ -e "$folder" ] && { echo "There is already something named ${folder##*/} here."; exit 1; }
names="$(unzip -l "$1" 2>&1)" || { echo "This zip file cannot be read:"; echo "$names" | tail -n 3; exit 1; }
if echo "$names" | sed 1,3d | grep -q -e ' /' -e '\.\./' -e '\\'; then echo "This zip file wants to write outside its own folder. It was not unpacked."; exit 1; fi
echo "$names" | sed -n 's/^ *[0-9][0-9]*  *[0-9-]*  *[0-9:]*  *//p' | "$INKTOP_RUN/luajit" "$INKTOP_RUN/may-write.lua" "$folder" names || exit 1
need="$(echo "$names" | awk 'END { print int($1 / 1024) }')"
free="$(df -k "${1%/*}" | awk 'NR > 1 { n = NF > 5 ? $(NF - 2) : $3 } END { print n }')"
[ "${need:-0}" -lt "$((${free:-0} - 20000))" ] || { echo "There is not enough space: $((need / 1024)) MB are needed."; exit 1; }
mkdir "$folder" || exit 1
if ! said="$(unzip -q "$1" -d "$folder" 2>&1 < /dev/null)"; then
    echo "It could not be unpacked completely. What came out is in ${folder##*/}."; echo "$said" | tail -n 5; exit 1
fi
echo "Unpacked into ${folder##*/}"
