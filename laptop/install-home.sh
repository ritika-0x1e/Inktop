#!/bin/sh
# Copies Inktop's home to a Kindle plugged in as a USB drive. Run it again to update: the other parts that are there are updated with it.
# Settings, wallpapers and your own app files stay.
# Usage: ./install-home.sh /path/to/the/Kindle/drive
. "$(dirname "$0")/parts.sh"
check_drive "$1"
needs_koreader
for part in home files browser dashboard commands; do        # they share files, so all of them get the same version
    if [ "$part" = home ] || installed "$part"; then install_part "$part"; fi
done
for app in $(all_apps); do if installed "$app"; then install_part "$app"; fi; done
old_items update

conf="$DRIVE/inktop/settings.conf"
[ -f "$conf" ] || cat > "$conf" <<'CONF' || exit 1
# Inktop's settings. Updates never change this file.
# clock_style: bold, dots, dial or classic. Easier in System on the Kindle
clock_style=bold
# reader: what the tile Read opens, koreader or verso. If it is missing, the other opens
reader=koreader
# wallpaper: a file name in inktop/wallpapers. Empty: a plain page
wallpaper=
# The place for the weather, one decimal is enough. Empty: no weather. Easier in System on the Kindle
latitude=
longitude=
# Remote turns off after this many minutes, also while a laptop is connected. 120 is the most
remote_minutes=120
# The first day of a week in the dashboard's calendar: monday or sunday
week_starts=monday
CONF

for f in "$REPO"/wallpapers/*.png "$REPO"/wallpapers/*.jpg "$REPO"/wallpapers/*.jpeg; do
    [ -f "$f" ] || continue
    mkdir -p "$DRIVE/inktop/wallpapers" || exit 1
    [ -e "$DRIVE/inktop/wallpapers/${f##*/}" ] || cp "$f" "$DRIVE/inktop/wallpapers/" || stop "Could not copy ${f##*/}"
done
[ -z "$(setting wallpaper)" ] && [ -f "$DRIVE/inktop/wallpapers/ridges.png" ] && set_setting wallpaper ridges.png

if [ -z "$(setting latitude)" ]; then
    echo "The weather comes from Open-Meteo, for a place you give here, rounded to about 11 km."
    printf 'Latitude and longitude, such as 52.5 13.4, or Enter to choose it on the Kindle: '
    read -r lat lon rest
    lat="$(echo "$lat" | tr -d ',')"
    if [ -n "$lat" ]; then
        place="$(awk -v a="$lat" -v b="$lon" 'BEGIN { n = "^[-+]?[0-9]+([.][0-9]+)?$"; if (a ~ n && b ~ n && a >= -90 && a <= 90 && b >= -180 && b <= 180) printf "%.1f %.1f", a, b }')"
        if [ -n "$place" ]; then set_setting latitude "${place% *}"; set_setting longitude "${place#* }"
        else echo "That was not understood, so there is no weather for now. Choose the place on the Kindle, in System."; fi
    fi
fi
sync
echo "The home is on the Kindle. Next: eject and unplug it, and tap Inktop in the library."
