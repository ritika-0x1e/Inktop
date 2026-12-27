# Shared by home.sh and app.sh. Read with ". common.sh"; not a program of its own.
# Everything runs from a copy in /tmp: /mnt/us belongs to the laptop when the cable makes the Kindle a USB drive.
SRC="${INKTOP_HOME:-/mnt/us/inktop}"
US="${INKTOP_US:-/mnt/us}"
KOREADER="${INKTOP_KOREADER:-/mnt/us/koreader}"
TMP="$(cd "${INKTOP_TMP:-/tmp}" && pwd -P)" || exit 1
ROOT="${INKTOP_ROOT:-}"
export DISPLAY="${DISPLAY:-:0}" GIO_USE_VFS=local

drive_taken() { ! grep -q ' /mnt/base-us ' "$ROOT/proc/mounts"; }

copy_lua() { cmp -s "$KOREADER/luajit" "$1/luajit" || { cp "$KOREADER/luajit" "$1/luajit.new" && chmod 700 "$1/luajit.new" && mv "$1/luajit.new" "$1/luajit"; }; }   # it may be running
copy_part() {  # copy_part <folder> <part>...: the shared files and the named parts, all in one folder
    to="$1"; shift
    mkdir -p "$to/icons" || return 1
    copy_lua "$to" || return 1
    cp "$SRC/device.conf" "$SRC/ui/ui.lua" "$SRC/ui/style.lua" "$SRC"/lib/* "$to/" || return 1
    for part in "$@"; do [ -d "$SRC/$part" ] || continue; cp "$SRC/$part"/* "$to/" || return 1; done
    cp "$SRC"/icons/*.svg "$to/icons/" 2>/dev/null
    mkdir -p "$to/fonts" && cp "$SRC"/fonts/* "$to/fonts/" 2>/dev/null          # without them the clock Classic is drawn as Bold
    return 0
}

tested_device() {  # only the Kindle and firmware in device.conf
    . "$SRC/device.conf" || return 1
    board="$(tr '\0' '\n' < "$ROOT/proc/device-tree/compatible" 2>/dev/null | head -n 1)"
    firmware="$(sed -n 's/^Kindle \([0-9.]*\).*/\1/p' "$ROOT/etc/prettyversion.txt" 2>/dev/null)"
    [ "$board" = "$DEVICE_BOARD" ] && [ "$firmware" = "$DEVICE_FIRMWARE" ]
}

note() {  # note <title> <text>: a page that only says something. Stays until it is closed
    mkdir -p "$TMP/inktop-note" && copy_lua "$TMP/inktop-note" && cp "$SRC/ui/ui.lua" "$SRC/ui/style.lua" "$SRC/lib/note.lua" "$TMP/inktop-note/" || return 1
    ( cd / && exec "$TMP/inktop-note/luajit" "$TMP/inktop-note/note.lua" "$1" "$2" )
}
