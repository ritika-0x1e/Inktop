#!/bin/sh
# Saves the whole screen after 5 seconds, whatever is on it then. Started by System, which closes. Runs from the copy in /tmp.
# Started again while it counts, the first one gives up. Shows nothing itself, or it would be in the picture: why nothing was saved stands in the file
# problem, and System says it the next time it opens.
US="${INKTOP_US:-/mnt/us}"; ROOT="${INKTOP_ROOT:-}"
T="$(cd "${INKTOP_TMP:-/tmp}" && pwd -P)/inktop-screenshot"
. "$(dirname "$0")/device.conf" || exit 1
mkdir -p "$T" || exit 1
rm -f "$T/problem"
echo $$ > "$T/turn"
sleep 5
[ "$(cat "$T/turn" 2>/dev/null)" = $$ ] || exit 0
shot="$T/$$.png"
refuse() { rm -f "$shot" "$to.new"; echo "No screenshot: $1" > "$T/problem"; exit 1; }
to="$T/none"
taken() { ! grep -q ' /mnt/base-us ' "$ROOT/proc/mounts"; }
case "$(lipc-get-prop com.lab126.powerd state 2>/dev/null)" in *creenSaver* | *uspend*) refuse "the Kindle was locked" ;; esac
taken && refuse "a computer had the drive"
"$ROOT$SCREENSHOT" -f "$shot" > /dev/null 2>&1 < /dev/null
[ -s "$shot" ] || refuse "the Kindle's own program for it did not work"
taken && refuse "a computer had the drive"
name="screenshot_$(date +%Y-%m-%d_%H-%M-%S)"; to="$US/$name.png"
[ -e "$to" ] && to="$US/${name}_2.png"
cp "$shot" "$to.new" 2>/dev/null && mv "$to.new" "$to" || refuse "it could not be saved. Is the drive full?"
rm -f "$shot"
