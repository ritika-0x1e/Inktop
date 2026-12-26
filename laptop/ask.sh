#!/bin/bash
# Asks the Kindle to allow this laptop. connect.sh runs it. How it works is written in kindle/inktop/ui/ask.lua.
# Usage: ask.sh <address> <port> <this laptop's key file> <file with the Kindle's key>
ADDRESS="$1" PORT="$2" KEY="$3" KNOWN="$4"

read -r type key _ < "$KEY.pub"
[ "$type" = ssh-ed25519 ] || { echo "$KEY.pub is not an ed25519 key."; exit 1; }
name="$(hostname | tr -cd 'A-Za-z0-9._-' | cut -c1-32)"
hash() { printf %s "$1" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1; }

mine="$(od -An -tx1 -N16 /dev/urandom | tr -d ' \n')"
{ exec 3<> "/dev/tcp/$ADDRESS/$PORT"; } 2>/dev/null || { echo "The Kindle does not answer at $ADDRESS. Is Remote on?"; exit 1; }
echo "inktop 1 $(hash "commit $mine $key ${name:-laptop}")" >&3
read -r -t 45 theirs kindle_key <&3
case "$theirs" in busy | "") echo "The Kindle is busy with another request, or was just asked. Try again in a moment."; exit 1 ;; esac
[[ "$theirs" =~ ^[0-9a-f]{32}$ && "$kindle_key" =~ ^AAAAC3NzaC1lZDI1NTE5AAAAI[A-Za-z0-9+/]{43}$ ]] || { echo "The answer was not from Inktop."; exit 1; }

known="$(sed -n 's/^inktop-kindle ssh-ed25519 //p' "$KNOWN" 2>/dev/null)"
if [ -n "$known" ] && [ "$known" != "$kindle_key" ]; then
    echo "This is not the Kindle this laptop knows. If you removed Remote's keys from it yourself, delete $KNOWN and run this again."
    exit 1
fi
echo "$mine $key ${name:-laptop}" >&3
read -r -t 20 answer <&3
[ "$answer" = wait ] || { echo "The Kindle did not understand the request."; exit 1; }

sum="$(hash "code $mine $theirs $key $kindle_key ${name:-laptop}")"
code="$(printf %06d $((16#${sum:0:8} % 1000000)))"
echo "The Kindle asks whether this laptop is allowed."
echo
echo "    Code: ${code:0:3} ${code:3}"
echo
echo "Tap Allow there only if it shows the same code."
read -r -t 90 answer <&3
case "$answer" in
    once) echo "Allowed once." ;;
    always) echo "Always allowed." ;;
    *) echo "Not allowed."; exit 1 ;;
esac
[ -n "$known" ] && exit 0
# The code also covers the Kindle's own key, so from now on another device at this address is refused.
printf 'Did the Kindle show %s? [y/N] ' "${code:0:3} ${code:3}"
if { : < /dev/tty; } 2>/dev/null; then read -r answer < /dev/tty; else read -r answer; echo; fi
[ "$answer" = y ] || [ "$answer" = Y ] || { echo "Then do not connect. Somebody may be in between."; exit 1; }
( umask 077; echo "inktop-kindle ssh-ed25519 $kindle_key" > "$KNOWN" )
