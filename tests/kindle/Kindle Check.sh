#!/bin/sh
# Name: Kindle Check
# Author: inktop
# Never installed. To use it: copy it to documents/ on the drive, and tap it in the library. Uninstalling Inktop removes it and what it wrote.
# Reads system details and saves them to /mnt/us/inktop/check.txt.
# Changes no settings.

OUT_DIR=/mnt/us/inktop
OUT="$OUT_DIR/check.txt"
mkdir -p "$OUT_DIR" || exit 1

section() { echo; echo "== $1"; }

{
    echo "Kindle check: $(date)"
    section "System";             uname -a; cat /etc/prettyversion.txt; id
    section "Screen";             cat /sys/class/graphics/fb0/virtual_size /sys/class/graphics/fb0/rotate; eips -i
    section "Device tree";        tr '\0' ' ' < /proc/device-tree/compatible; echo
                                  tr '\0' ' ' < /proc/device-tree/model; echo
    section "Memory";             free -m
    section "Storage";            df -h
    section "USB network module"; find /lib/modules -name 'g_ether*' -o -name 'g_mass_storage*' -o -name 'g_file_storage*'
    section "USB modules loaded"; lsmod | grep '^g_'
    section "USB network switch"; lipc-get-prop com.lab126.volumd useUsbForNetwork
    section "KOReader SSH server"; ls -l /mnt/us/koreader/dropbear
    section "Terminal devices";   mount | grep devpts
    section "Tools Remote needs"; for t in lipc-set-prop lipc-send-event iptables ifconfig netstat setsid; do
                                      command -v "$t" || echo "missing: $t"; done
    section "Active app";         lipc-get-prop com.lab126.appmgrd activeApp
    section "Registered apps";    sqlite3 /var/local/appreg.db "select handlerId from handlerIds"
    section "Update files";       ls -l /usr/bin/ota*
    section "Upstart UI job";     status lab126_gui
} > "$OUT" 2>&1

sync
eips 2 2 "Check saved. Plug the Kindle into the laptop."
sleep 4
