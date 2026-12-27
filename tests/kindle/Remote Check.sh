#!/bin/sh
# Name: Remote Check
# Author: inktop
# Answers the open questions for Remote. Changes no settings and does not start SSH.
# Never installed. To use it: copy it to documents/ on the drive, and tap it in the library. Uninstalling Inktop removes it and what it wrote.
# Writes /mnt/us/inktop/check-remote.txt, and uses a folder in /tmp that it removes again.
# No Wi-Fi name, password or address is written down.

KO=/mnt/us/koreader
OUT=/mnt/us/inktop/check-remote.txt
T=/tmp/inktop-check
NOTES="$T/notes"

if [ "$0" != "$T/check.sh" ]; then          # go on from /tmp, so that the USB drive can be handed over
    [ -d "$T" ] && exit 1                   # already running
    mkdir "$T" && cp "$0" "$T/check.sh" || exit 1
    cd /
    setsid sh "$T/check.sh" < /dev/null > /dev/null 2>&1 &
    exit 0
fi

say() { eips -c; row=4; for l in "$@"; do eips 2 $row "$l"; row=$((row + 2)); done; }
section() { echo; echo "== $1"; }
no_addresses() { sed 's/[0-9]\{1,3\}\.[0-9]\{1,3\}\.[0-9]\{1,3\}\.[0-9]\{1,3\}/(address)/g; s/\([0-9A-Fa-f]\{2\}[:-]\)\{5\}[0-9A-Fa-f]\{2\}/(hardware address)/g'; }

usb_state() {
    for f in /sys/class/udc/*/state /sys/class/android_usb/*/state; do [ -f "$f" ] && echo "$f: $(cat "$f")"; done
    grep -E ' /mnt/(base-)?us ' /proc/mounts
    find /sys/devices -path '*lun*' -name file 2>/dev/null | while read -r f; do echo "$f: $(cat "$f")"; done
    lsmod | grep '^g_' | cut -d' ' -f1
    lipc-probe -v com.lab126.volumd | grep -v FreeSpace         # free space changes by itself
}

say "Checking. Wait for the next message."
{
    section "Wi-Fi interface"; ls /sys/class/net; ifconfig wlan0 | no_addresses
    lipc-get-prop com.lab126.wifid cmState; lipc-get-prop com.lab126.wifid enable
    section "Loopback"; ifconfig lo | no_addresses
    section "Sleep"; lipc-get-prop com.lab126.powerd preventScreenSaver; lipc-get-prop com.lab126.powerd state
    lipc-probe com.lab126.powerd
    section "Fingerprint tools"
    for t in openssl sha256sum base64 ssh-keygen dropbearkey; do command -v $t || echo "missing: $t"; done
    printf test | openssl dgst -sha256 -binary | openssl base64        # n4bQgYhMfWWaL+qgxVrQFaO/TxsrC4Is0V1sFbDwCgg=
    section "Running from /tmp"; ls -ld /tmp; grep -E ' (/tmp|/var|/var/tmp) ' /proc/mounts; df -h /tmp
    cp $KO/dropbear $KO/libs/libz.so.1 $T/ && chmod 700 $T/dropbear && $T/dropbear -V
    section "Shell tools"; ls -l /proc/$$/exe
    grep -c . /proc/$$/status; tail -c 5 /etc/prettyversion.txt | wc -c; printf '\013' | wc -c
    section "Firewall"; iptables -S 2>&1 | no_addresses
    section "Port 2022"; netstat -ltn | grep ':2022 ' || echo free
    section "USB before"; usb_state
} > "$NOTES" 2>&1

ask_cable() { say "Now plug the cable into the laptop for 20 seconds." "Then eject, unplug, and wait for Saved."; }
cable_in() { ! grep -qx "not attached" /sys/class/udc/*/state 2>/dev/null; }
sleep 4; ask_cable                          # the library redraws itself after a tap and would cover an earlier message

usb_state > "$T/first" 2>&1; cp "$T/first" "$T/last"
n=0; quiet=0; seen=no
while [ $n -lt 90 ]; do                     # about three to four minutes
    sleep 2; n=$((n + 1))
    usb_state > "$T/now" 2>&1
    if cmp -s "$T/now" "$T/last"; then quiet=$((quiet + 1)); else
        quiet=0
        { section "USB, step $n"; cat "$T/now"; } >> "$NOTES"
        cp "$T/now" "$T/last"
    fi
    if cable_in; then seen=yes; quiet=0; fi
    [ $seen = no ] && [ $((n % 8)) = 0 ] && ask_cable
    [ $seen = yes ] && [ $quiet -ge 8 ] && grep -q ' /mnt/us ' /proc/mounts && break
done

echo "cable seen: $seen" >> "$NOTES"

# Write only once the drive belongs to the Kindle again.
n=0
while ! grep -q ' /mnt/us ' /proc/mounts || grep -qx configured /sys/class/udc/*/state 2>/dev/null; do
    sleep 5; n=$((n + 1)); [ $n -gt 120 ] && { rm -rf "$T"; exit 1; }
done
mkdir -p /mnt/us/inktop && cp "$NOTES" "$OUT" && sync && if [ $seen = yes ]; then say "Saved. Plug the Kindle into the laptop again."; else say "Saved, but the cable was not seen. Tap Remote Check again."; fi
rm -rf "$T"
