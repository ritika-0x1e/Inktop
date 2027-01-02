# Shared by the install and uninstall scripts of the home, Files and the rest. Not a program of its own.
# Each part has a list of its files in kindle/inktop/parts/. An app or game of the owner's has it in its own folder: apps/<name>/parts.txt, or apps/<name>/kindle/parts.txt
# when it also has a part for a phone. Such an app needs nothing here: it is found by its folder. The list goes to the Kindle too, so that uninstalling removes exactly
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
needs_koreader() { [ -f "${DRIVE:?}/koreader/luajit" ] || stop "KOReader is not on this Kindle. Inktop uses its Lua to draw. Nothing was copied."; }
needs_home() {  # of the same version: the parts share files with it. So a change in a shared file needs a new number in kindle/inktop/version
    [ -f "${DRIVE:?}/inktop/parts/home.txt" ] || stop "Install the home first: laptop/install-home.sh. Nothing was copied."
    cmp -s "$REPO/kindle/inktop/version" "$DRIVE/inktop/version" || stop "The home on this Kindle is another version. Update it first: laptop/install-home.sh. Nothing was copied."
}
installed() { [ -f "${DRIVE:?}/inktop/parts/$1.txt" ]; }

old_items() {  # library items of earlier versions and of our checks. Only files that say they are ours
    for item in "Inktop Takeover" "Kindle Check" "Remote Check" "Window Test" "Dark Mode Test" "Typing Test" "Full Refresh Test" "Draw Test" "Lock Test"; do
        case "$1" in update) [ "$item" = "Inktop Takeover" ] || continue ;; esac        # an update leaves a check that is in use
        f="${DRIVE:?}/documents/$item.sh"
        if [ -f "$f" ] && grep -qx "# Author: inktop" "$f"; then rm -f "$f" || stop "Could not remove $item."; fi
    done
    [ "$1" = update ] || rm -f "${DRIVE:?}/inktop/ui/window-test.lua" "${DRIVE:?}/inktop/check.txt" "${DRIVE:?}/inktop/check-remote.txt"
    rmdir "${DRIVE:?}/inktop/ui" 2>/dev/null
    return 0
}

app_folder() {  # app_folder <name>: where the app of this name is kept in the repository. Fails when there is none, or no list of its files yet
    case "$1" in ""|*[!a-z0-9-]*) return 1 ;; esac
    for folder in "$REPO/apps/$1" "$REPO/apps/$1/kindle"; do [ -f "$folder/parts.txt" ] && { echo "$folder"; return 0; }; done
    return 1
}
all_apps() {  # their names, one on each line
    for folder in "$REPO"/apps/*/; do name="${folder%/}"; name="${name##*/}"; app_folder "$name" > /dev/null && echo "$name"; done
    return 0
}
check_app() {  # an app with the name of a system part would take that part's files
    { [ -e "$REPO/kindle/inktop/$1" ] || [ -f "$REPO/kindle/inktop/parts/$1.txt" ] || [ -f "$REPO/kindle/inktop/apps/$1.app" ]; } && stop "The app $1 has the name of a part of Inktop. Give its folder in apps/ another name. Nothing was copied."
    return 0
}
source_of() {  # the icons are kept once, in docs/design/icons; the files of an app in its own folder
    case "$1" in
        inktop/icons/*) echo "$REPO/docs/design/icons/${1##*/}"; return ;;
        inktop/apps/*.app) name="${1##*/}"; name="${name%.app}"; rest="$name.app" ;;
        inktop/*/*) rest="${1#inktop/}"; name="${rest%%/*}"; rest="${rest#*/}" ;;
        *) name="" ;;
    esac
    if own="$(app_folder "$name")"; then echo "$own/$rest"; else echo "$REPO/kindle/$1"; fi
}

ours() {  # is this a plain name of a file below inktop/ or documents/? A list on the drive could have been changed
    case "$1" in *..*|*/) return 1 ;; inktop/?*|documents/?*) return 0 ;; *) return 1 ;; esac
}

shared() {  # shared <file> <part>: does another part on the Kindle still need this file?
    for list in "${DRIVE:?}"/inktop/parts/*.txt; do
        [ -f "$list" ] && [ "${list##*/}" != "$2.txt" ] && grep -qxF -- "$1" "$list" && return 0
    done
    case "$1" in inktop/device.conf|inktop/ui/ui.lua|inktop/ui/style.lua) [ -f "${DRIVE:?}/inktop/connect.sh" ] && return 0 ;; esac      # Remote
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
    if own="$(app_folder "$1")"; then check_app "$1"; new="$own/parts.txt"; else new="$REPO/kindle/inktop/parts/$1.txt"; fi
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
