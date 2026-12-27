# Shared by the install and uninstall scripts of the home, Files and the rest. Not a program of its own.
# Each part has a list of its files in kindle/inktop/parts/. The list goes to the Kindle too, so that uninstalling removes exactly
# what was installed, and a file that two parts share stays until the last of them is gone.
# ${DRIVE:?} stops the script if the drive is not known, so nothing can ever be removed from the laptop itself.
REPO="$(cd "$(dirname "$0")/.." && pwd)" || exit 1
USAGE="Usage: $0 /path/to/the/Kindle/drive"

ask() { printf '%s [y/N] ' "$1"; read -r answer; [ "$answer" = y ] || [ "$answer" = Y ]; }
stop() { echo "$1"; exit 1; }

check_drive() {
    DRIVE="$1"
    [ -n "$DRIVE" ] && [ -d "$DRIVE/documents" ] && [ -d "$DRIVE/system" ] || stop "$USAGE"
}
needs_home() {  # of the same version: the parts share files with it
    [ -f "${DRIVE:?}/inktop/parts/home.txt" ] || stop "Install the home first: laptop/install-home.sh. Nothing was copied."
    cmp -s "$REPO/kindle/inktop/version" "$DRIVE/inktop/version" || stop "The home on this Kindle is another version. Update it first: laptop/install-home.sh. Nothing was copied."
    [ -f "$DRIVE/inktop/tools/luajit" ] || stop "Inktop's own programs are not on this Kindle. Install the home again: laptop/install-home.sh. Nothing was copied."
}
installed() { [ -f "${DRIVE:?}/inktop/parts/$1.txt" ]; }

# Inktop's own programs, from laptop/build-tools.sh. The home and Remote both need them, so each installs all of them, and the last to go
# removes them. tools.txt has what each file must be. They are not in git, so they may be missing or another build.
TOOLS_FROM="${INKTOP_TOOLS_FROM:-$REPO/tools/kindle}"
TOOLS_LIST="${INKTOP_TOOLS_LIST:-$REPO/laptop/tools.txt}"
checksum() { { sha256sum 2>/dev/null || shasum -a 256; } < "$1" | cut -d' ' -f1; }
tool_files() { sed -n 's/^[0-9a-f]\{64\}  \([A-Za-z0-9][A-Za-z0-9._/-]*\).*/\1/p' "$TOOLS_LIST"; }
check_tools() {  # before anything is copied
    [ -n "$(tool_files)" ] || stop "This copy of Inktop is not complete: laptop/tools.txt is missing or empty. Nothing was copied."
    for f in $(tool_files); do
        [ -f "$TOOLS_FROM/$f" ] || stop "Inktop's own programs are not here: $f is missing in $TOOLS_FROM. Build them with laptop/build-tools.sh. Nothing was copied."
        grep -q "^$(checksum "$TOOLS_FROM/$f")  $f\( \|\$\)" "$TOOLS_LIST" || stop "$TOOLS_FROM/$f is not the file named in laptop/tools.txt: its checksum differs. Nothing was copied."
    done
}
install_tools() {
    mkdir -p "${DRIVE:?}/inktop/tools/licences" || exit 1
    for f in $(tool_files); do
        cmp -s "$TOOLS_FROM/$f" "$DRIVE/inktop/tools/$f" || { cp "$TOOLS_FROM/$f" "$DRIVE/inktop/tools/$f" && cmp -s "$TOOLS_FROM/$f" "$DRIVE/inktop/tools/$f"; } ||
            stop "Could not copy $f. Is the drive full? Run this again, or uninstall."
    done
    cp "$TOOLS_LIST" "$DRIVE/inktop/tools/list.txt" || exit 1
}
remove_tools() {  # unless the home or Remote is still there
    [ -f "${DRIVE:?}/inktop/connect.sh" ] || ls "$DRIVE"/inktop/parts/*.txt > /dev/null 2>&1 || rm -rf "${DRIVE:?}/inktop/tools"
}

old_items() {  # library items of earlier versions and of our checks. Only files that say they are ours
    for item in "Inktop Takeover" "Kindle Check" "Remote Check" "Window Test"; do
        case "$1" in update) [ "$item" = "Inktop Takeover" ] || continue ;; esac        # an update leaves a check that is in use
        f="${DRIVE:?}/documents/$item.sh"
        if [ -f "$f" ] && grep -qx "# Author: inktop" "$f"; then rm -f "$f" || stop "Could not remove $item."; fi
    done
    [ "$1" = update ] || rm -f "${DRIVE:?}/inktop/ui/window-test.lua" "${DRIVE:?}/inktop/check.txt" "${DRIVE:?}/inktop/check-remote.txt"
    rmdir "${DRIVE:?}/inktop/ui" 2>/dev/null
    return 0
}

source_of() {  # the app and weather drawings are kept once, in docs/design/icons
    if [ -f "$REPO/kindle/$1" ]; then echo "$REPO/kindle/$1"; else echo "$REPO/docs/design/icons/${1##*/}"; fi
}

ours() {  # is this a plain name of a file below inktop/ or documents/? A list on the drive could have been changed
    case "$1" in *..*|*/) return 1 ;; inktop/?*|documents/?*) return 0 ;; *) return 1 ;; esac
}

shared() {  # shared <file> <part>: does another part on the Kindle still need this file?
    for list in "${DRIVE:?}"/inktop/parts/*.txt; do
        [ -f "$list" ] && [ "${list##*/}" != "$2.txt" ] && grep -qxF -- "$1" "$list" && return 0
    done
    case "$1" in inktop/device.conf|inktop/tools.sh|inktop/ui/ui.lua|inktop/ui/style.lua) [ -f "${DRIVE:?}/inktop/connect.sh" ] && return 0 ;; esac      # Remote
    return 1
}

remove_file() {  # one file, and the folders that are empty then
    ours "$1" || return 1
    rm -f "${DRIVE:?}/${1:?}" || return 1
    folder="${1%/*}"
    while [ "$folder" != inktop ] && [ "$folder" != documents ]; do
        rmdir "${DRIVE:?}/${folder:?}" 2>/dev/null || break
        folder="${folder%/*}"
    done
    return 0
}

install_part() {
    new="$REPO/kindle/inktop/parts/$1.txt"
    while IFS= read -r f; do [ -f "$(source_of "$f")" ] || stop "This copy of Inktop is not complete: $f is missing. Nothing was copied."; done < "$new" || exit 1
    old="${DRIVE:?}/inktop/parts/$1.txt"
    if [ -f "$old" ]; then                  # an update: what this version no longer has goes
        while IFS= read -r f; do
            ours "$f" || continue
            grep -qxF -- "$f" "$new" || shared "$f" "$1" || remove_file "$f"
        done < "$old"
    fi
    mkdir -p "$DRIVE/inktop/parts" && cp "$new" "$old" || exit 1
    while IFS= read -r f; do
        from="$(source_of "$f")"
        mkdir -p "$DRIVE/${f%/*}" && cp "$from" "$DRIVE/$f" && cmp -s "$from" "$DRIVE/$f" || stop "Could not copy $f. Is the drive full? Run this again, or uninstall."
    done < "$new" || exit 1
}

uninstall_part() {
    old="${DRIVE:?}/inktop/parts/${1:?}.txt"
    [ -f "$old" ] || stop "This part is not on the Kindle."
    while IFS= read -r f; do
        ours "$f" || continue
        shared "$f" "$1" || remove_file "$f" || stop "Could not remove $f."
    done < "$old" || exit 1
    rm -f "${old:?}"
    rmdir "${DRIVE:?}/inktop/parts" 2>/dev/null
    return 0
}

set_setting() {  # set_setting <name> <value>
    conf="${DRIVE:?}/inktop/settings.conf"
    if grep -q "^$1=" "$conf"; then sed "s|^$1=.*|$1=$2|" "$conf" > "$conf.new" && mv "$conf.new" "$conf"; else echo "$1=$2" >> "$conf"; fi || exit 1
}
setting() { sed -n "s/^$1=//p" "${DRIVE:?}/inktop/settings.conf" 2>/dev/null | head -n 1; }
