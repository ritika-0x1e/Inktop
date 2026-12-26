#!/bin/sh
# Opens a terminal on the Kindle over the USB cable. Linux with NetworkManager for now.
# Tap Connect on the Kindle and plug in the cable first.
# Extra words are run on the Kindle: ./connect.sh free -m

KINDLE=192.168.15.244
LAPTOP=192.168.15.201
PROFILE=inktop
KEY="${INKTOP_KEY:-$HOME/.ssh/inktop}"

[ "$(uname)" = Linux ] || { echo "This script supports Linux only so far."; exit 1; }
[ -f "$KEY" ] || { echo "No Kindle key at $KEY. Run add-laptop.sh first."; exit 1; }

find_kindle() {  # the network interface whose USB maker is Amazon (1949)
    for i in /sys/class/net/*; do
        d="$(readlink -f "$i/device" 2>/dev/null)" || continue
        while [ -n "$d" ] && [ "$d" != / ]; do
            if [ -f "$d/idVendor" ]; then
                case "$(cat "$d/idVendor"):$(cat "$d/idProduct")" in 1949:* | 0525:a4a2) basename "$i"; return 0 ;; esac
                break
            fi
            d="$(dirname "$d")"
        done
    done
    return 1
}

echo "Looking for the Kindle on the USB cable..."
n=0
until IFACE="$(find_kindle)"; do
    n=$((n + 1))
    [ $n -gt 20 ] && { echo "Not found. Is Connect on, and the cable plugged in?"; exit 1; }
    sleep 1
done
echo "Found it: $IFACE"

nmcli -t -f NAME connection show | grep -qx "$PROFILE" ||
    nmcli connection add type ethernet con-name "$PROFILE" ifname "*" connection.autoconnect no \
        ipv4.method manual ipv4.addresses "$LAPTOP/24" ipv4.never-default yes ipv6.method disabled > /dev/null || exit 1
nmcli connection up "$PROFILE" ifname "$IFACE" > /dev/null || exit 1

exec ssh -i "$KEY" -o IdentitiesOnly=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new \
    -o UserKnownHostsFile="$HOME/.ssh/inktop_known_hosts" "root@$KINDLE" "$@"
