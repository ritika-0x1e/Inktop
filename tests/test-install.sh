#!/bin/sh
# Installs and uninstalls Inktop's parts on a folder that stands in for the Kindle's drive. Usage: tests/test-install.sh
cd "$(dirname "$0")/.." || exit 1
T="$(mktemp -d)" || exit 1
trap 'rm -r "${T:?}"' EXIT
SH="${TEST_SH:-dash}"; bad=0; n=0
ok() { if [ "$2" = 0 ]; then echo "ok   $1"; else echo "FAIL $1"; bad=1; sed 's/^/     /' "$T/out"; fi; }
run() { script="$1"; printf "$2" | $SH "laptop/$script" "$K" > "$T/out" 2>&1; }
files() { (cd "$K" && find . -type f | sort); }
fresh() {  # a new, empty drive each time
    n=$((n + 1)); K="$T/My Kindle $n"
    mkdir -p "$K/documents" "$K/system"; echo book > "$K/documents/book.txt"
    [ -z "$INKTOP_TEST_KOREADER" ] || { mkdir "$K/koreader"; echo x > "$K/koreader/luajit"; echo x > "$K/koreader/dropbear"; }
}
# Stand-ins for Inktop's own programs, with a list of their own
export INKTOP_TOOLS_FROM="$T/tools" INKTOP_TOOLS_LIST="$T/tools.txt"
mkdir -p "$T/tools/licences"; for f in luajit dropbear dropbearkey scp licences/LuaJIT.txt; do echo "$f" > "$T/tools/$f"; done
{ echo "# a list"; ( cd "$T/tools" && sha256sum luajit dropbear dropbearkey scp licences/LuaJIT.txt ) | sed 's/$/  Something 1  https:\/\/example.org/'; } > "$T/tools.txt"
own() { [ -z "$(cd "$T/tools" && find . -type f | while IFS= read -r f; do cmp -s "$f" "$K/inktop/tools/$f" || echo "$f"; done)" ] && cmp -s "$T/tools.txt" "$K/inktop/tools/list.txt"; }

for f in kindle/inktop/parts/*.txt; do
    p="$(basename "$f" .txt)"
    missing="$(while IFS= read -r l; do [ -f "kindle/$l" ] || [ -f "docs/design/icons/${l##*/}" ] || echo "$l"; done < "$f")"
    [ -z "$missing" ]; ok "every file in the list of $p exists $missing" $?
done
unlisted="$(cd kindle && find inktop documents -type f | grep -v -e '^inktop/parts/' -e 'inktop/connect.sh' -e 'inktop/ui/\(open.sh\|remote.lua\|ask.lua\|answers.lua\|approve.lua\)' -e 'documents/Connect.sh' |
    while IFS= read -r f; do grep -qxF -- "$f" inktop/parts/*.txt || echo "$f"; done)"
[ -z "$unlisted" ]; ok "every file belongs to a part $unlisted" $?

left="$(grep -rnil koreader kindle laptop | sort | tr "\n" " ")"
want="kindle/inktop/connect.sh kindle/inktop/dashboard/data.lua kindle/inktop/dashboard/draw-dashboard.lua kindle/inktop/device.conf kindle/inktop/home/front.lua kindle/inktop/home/home.lua kindle/inktop/lib/fs.lua kindle/inktop/lib/kindle.lua kindle/inktop/lib/readers.lua kindle/inktop/ui/remote.lua laptop/build-tools.sh laptop/install-home.sh "
[ "$left" = "$want" ]; ok "KOReader is named only where it is a reader, in the fallback, and as the maker of the compiler $left" $?
[ -z "$(grep -rnE "koreader/(luajit|dropbear|dbclient|libs)" kindle laptop | grep -v "^kindle/inktop/connect.sh:")" ] && [ "$(grep -c '\$KOREADER/' kindle/inktop/connect.sh)" = 4 ]; ok "its programs only in Remote's fallback" $?

fresh; before="$(files)"
for p in luajit licences/LuaJIT.txt; do
    mv "$T/tools/$p" "$T/away"; run install-home.sh ""; [ $? != 0 ] && [ "$(files)" = "$before" ] && grep -q "$p is missing.*build-tools.sh" "$T/out"; ok "without our $p nothing is copied" $?
    echo other > "$T/tools/$p"; for i in home remote; do run install-$i.sh ""; [ $? != 0 ] && [ "$(files)" = "$before" ] && grep -q "checksum differs" "$T/out"; ok "nor with another $p: $i" $?; done
    mv "$T/away" "$T/tools/$p"
done
$SH laptop/install-home.sh "$T" > "$T/out" 2>&1; [ $? != 0 ]; ok "another folder is refused" $?
$SH laptop/uninstall-home.sh "" > "$T/out" 2>&1; [ $? != 0 ]; ok "and so is no folder at all" $?
run install-home.sh "52.5234, 13.4055\n"; ok "the home installs" $?
own; ok "with our own programs, their licences and the list" $?
grep -qx reader=amazon "$K/inktop/settings.conf"; ok "a new install reads with Amazon's reader" $?
grep -qx latitude=52.5 "$K/inktop/settings.conf" && grep -qx longitude=13.4 "$K/inktop/settings.conf"; ok "the place is rounded" $?
! grep -q takeover "$K/inktop/settings.conf" && [ ! -e "$K/documents/Inktop Takeover.sh" ]; ok "there is no switch for coming back any more" $?
[ -f "$K/inktop/icons/read.svg" ] && [ -f "$K/documents/Inktop.sh" ] && [ -f "$K/inktop/fonts/OFL.txt" ]; ok "pictures, the font with its licence, and the library item are there" $?
[ ! -f "$K/inktop/connect.sh" ] && [ ! -f "$K/documents/Connect.sh" ]; ok "Remote is not installed by it" $?
echo mine > "$K/inktop/apps/mine.app"; echo changed > "$K/inktop/apps/read.app"; echo old > "$K/inktop/lib/old.lua"; echo x > "$K/outside"
printf 'inktop/lib/old.lua\n../outside\noutside\ninktop/../outside\n' >> "$K/inktop/parts/home.txt"
sed 's/^reader=.*/reader=koreader/' "$K/inktop/settings.conf" > "$T/c"; cp "$T/c" "$K/inktop/settings.conf"; echo old > "$K/inktop/tools/luajit"
printf 'takeover=on\ncells=read:1.1\n' >> "$K/inktop/settings.conf"; kept="$(cat "$K/inktop/settings.conf")"
run install-home.sh ""; ok "installing again updates" $?; own; ok "our programs too" $?
[ "$(cat "$K/inktop/settings.conf")" = "$kept" ] && [ "$(cat "$K/inktop/apps/mine.app")" = mine ] && grep -q name=Read "$K/inktop/apps/read.app"; ok "settings and own app files stay" $?
[ ! -e "$K/inktop/lib/old.lua" ] && [ -e "$K/outside" ]; ok "files of the old version go, and nothing outside" $?
run uninstall-home.sh "n\n"; [ -f "$K/documents/Inktop.sh" ]; ok "uninstalling asks first" $?
run uninstall-home.sh "y\nn\nn\n"
[ -f "$K/inktop/settings.conf" ] && [ -f "$K/inktop/apps/mine.app" ] && [ ! -e "$K/inktop/home" ] && [ ! -e "$K/inktop/lib" ] && [ ! -e "$K/documents/Inktop.sh" ]; ok "it leaves settings and own files" $?

fresh; before="$(files)"; run install-home.sh "\n"; run uninstall-home.sh "y\ny\ny\n"; [ "$(files)" = "$before" ]; ok "or removes everything" $?
run install-home.sh "north 5\n"; grep -qx latitude= "$K/inktop/settings.conf"; ok "a place that makes no sense is left out" $?
run install-remote.sh ""; ok "Remote installs next to it" $?
run uninstall-home.sh "y\ny\ny\n"
[ -f "$K/inktop/ui/ui.lua" ] && [ -f "$K/inktop/device.conf" ] && [ -f "$K/inktop/connect.sh" ] && [ ! -e "$K/inktop/home" ] && [ -f "$K/inktop/tools.sh" ] && own; ok "uninstalling the home leaves Remote whole" $?
run install-home.sh "\n"; run uninstall-remote.sh "y\ny\n"
[ -f "$K/inktop/ui/ui.lua" ] && [ -f "$K/inktop/device.conf" ] && [ ! -e "$K/inktop/connect.sh" ] && [ -f "$K/inktop/tools.sh" ] && own; ok "uninstalling Remote leaves the home whole" $?
run uninstall-home.sh "y\ny\ny\n"; [ "$(files)" = "$before" ]; ok "and after both nothing is left" $?

# The parts that need the home
fresh; before="$(files)"
for part in files browser dashboard commands; do run install-$part.sh ""; [ $? != 0 ] && [ "$(files)" = "$before" ]; ok "$part is not copied without the home" $?; done
run install-home.sh "\n"; echo mine > "$K/inktop/apps/mine.app"; with_home="$(files)"
for part in files browser dashboard commands; do
    run install-$part.sh ""; ok "$part installs" $?
    missing="$(while IFS= read -r l; do [ -f "$K/$l" ] || echo "$l"; done < "kindle/inktop/parts/$part.txt")"
    [ -z "$missing" ]; ok "all of it $missing" $?
    run install-$part.sh ""; ok "again, as an update" $?
    run uninstall-$part.sh "y\ny\n"; [ "$(files)" = "$with_home" ]; ok "and goes without a trace" $?
done
for part in files browser dashboard commands; do run install-$part.sh ""; done
[ "$(cd "$K/inktop/apps" && ls | tr "\n" " ")" = "browser.app files.app gallery.app kindle-home.app mine.app read.app remote.app settings.app system.app terminal.app " ]; ok "with everything installed: these tiles, and none for Commands, Web or Wallpaper" $?
echo x > "$K/inktop/links.txt"; mkdir -p "$K/inktop/commands" "$K/inktop/actions"; echo x > "$K/inktop/commands/own.sh"; echo x > "$K/inktop/actions/own.sh"
for part in files browser dashboard commands; do                # each one goes, and the others stay whole
    run uninstall-$part.sh "y\nn\n"; missing=""
    for list in "$K"/inktop/parts/*.txt; do missing="$missing$(while IFS= read -r l; do [ -f "$K/$l" ] || echo "$l"; done < "$list")"; done
    [ -z "$missing" ]; ok "after removing $part the rest is whole $missing" $?
done
[ -f "$K/inktop/links.txt" ] && [ -f "$K/inktop/commands/own.sh" ] && [ -f "$K/inktop/actions/own.sh" ]; ok "own links, commands and actions stay" $?

# From the first version to this one. The first one, as far as it matters here: its lists, tiles, folders and settings
fresh; book="$(files)"; mkdir -p "$K/inktop/parts" "$K/inktop/apps" "$K/inktop/icons" "$K/inktop/takeover" "$K/inktop/wallpaper" "$K/inktop/wallpapers" "$K/inktop/keys" "$K/inktop/lib" "$K/inktop/ui"
old() { list="$1"; shift; for f in "$@"; do mkdir -p "$K/${f%/*}"; echo old > "$K/$f"; echo "$f" >> "$K/inktop/parts/$list.txt"; done; }
old home inktop/apps/web.app inktop/apps/browser.app inktop/apps/koreader.app inktop/icons/web.svg inktop/icons/koreader.svg inktop/takeover/takeover.lua inktop/lib/kindle.lua inktop/lib/list.lua "documents/Inktop.sh" "documents/Inktop Takeover.sh" inktop/version
old files inktop/apps/files.app inktop/apps/wallpaper.app inktop/icons/wallpaper.svg inktop/wallpaper/wallpaper.lua inktop/lib/list.lua
old commands inktop/apps/commands.app inktop/saved/saved.lua
old browser inktop/browser/browser.lua inktop/lib/list.lua
for i in "Kindle Check" "Inktop Takeover"; do printf '#!/bin/sh\n# Author: inktop\n' > "$K/documents/$i.sh"; done
echo "not ours" > "$K/documents/Window Test.sh"; echo x > "$K/inktop/check.txt"; echo x > "$K/inktop/check-remote.txt"
printf 'takeover=off\nclock_style=segments\nwallpaper=own.png\nlatitude=1.0\nlongitude=2.0\n' > "$K/inktop/settings.conf"; kept="$(cat "$K/inktop/settings.conf")"
owner="inktop/keys/authorized_keys inktop/links.txt inktop/wallpapers/own.png inktop/commands/own.sh inktop/actions/own.sh inktop/apps/mine.app"
mkdir -p "$K/inktop/commands" "$K/inktop/actions"; for f in $owner; do echo mine > "$K/$f"; done
mine() { for f in $owner; do [ "$(cat "$K/$f")" = mine ] || return 1; done; [ "$(cat "$K/inktop/settings.conf")" = "$kept" ]; }
run install-files.sh ""; [ $? != 0 ] && grep -q "Update it first" "$T/out"; ok "over a first version, the home comes first" $?
run install-home.sh ""; ok "the home updates it" $?
gone=""; for f in inktop/apps/commands.app inktop/apps/web.app inktop/apps/koreader.app inktop/apps/wallpaper.app inktop/icons/web.svg inktop/icons/wallpaper.svg inktop/icons/koreader.svg inktop/takeover inktop/wallpaper "documents/Inktop Takeover.sh"; do [ -e "$K/$f" ] && gone="$gone $f"; done
[ -z "$gone" ]; ok "its old tiles, folders and the takeover item are gone $gone" $?
missing=""; for list in "$K"/inktop/parts/*.txt; do missing="$missing$(while IFS= read -r l; do [ -f "$K/$l" ] && ! grep -qx old "$K/$l" || echo "$l"; done < "$list")"; done
[ -z "$missing" ]; ok "the parts that were there are updated with it $missing" $?
[ ! -e "$K/inktop/parts/dashboard.txt" ]; ok "and no others are added" $?
mine; ok "keys, links, wallpapers, commands, actions, apps and settings stay" $?
icons="$(for a in "$K"/inktop/apps/*.app; do i="$(sed -n 's/^icon=//p' "$a")"; [ -z "$i" ] || [ -f "$K/inktop/icons/${i%.svg}.svg" ] || echo "$i"; done)"; [ -z "$icons" ]; ok "every tile has its icon $icons" $?
run uninstall-browser.sh "y\nn\n"; run uninstall-commands.sh "y\n"; run uninstall-files.sh "y\n"; [ -z "$(ls "$K/inktop/apps" | grep -e files -e gallery -e wallpaper)" ]; ok "without Files there are no tiles for it" $?
run uninstall-home.sh "y\nn\nn\n"; mine; ok "uninstalling keeps them too" $?
left="$(files | grep -v -e '^./inktop/\(keys\|links.txt\|wallpapers\|commands\|actions\|apps/mine.app\|settings.conf\)')"
[ "$left" = "$(printf '%s\n./documents/Window Test.sh\n' "$book" | sort)" ]; ok "the checks and what they wrote go, somebody else's file of that name does not" $?
exit $bad
