#!/bin/sh
# Runs kindle/inktop/connect.sh on a computer with stand-ins for the Kindle's own commands.
# It checks the script's logic, not a real Kindle.
cd "$(dirname "$0")/.." || exit 1
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
B="$T/bin"; mkdir -p "$B" "$T/run" "$T/net" "$T/mod" "$T/us/koreader" "$T/us/inktop/ssh/settings/SSH"
SH="${TEST_SH:-dash}"   # not busybox: its built-in commands would bypass the stand-ins
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$B/$1"; chmod +x "$B/$1"; }
stub eips 'echo "$*" >> "$T/screen"'
stub lipc-send-event 'exit 0'
stub sleep '[ "$1" -gt 100 ] && exec /bin/sleep 3; exit 0'
stub iptables 'echo "$*" >> "$T/fw"'
stub ifconfig '[ -e "$T/noaddr" ] && [ "$2" != down ] && exit 1; exit 0'
stub netstat 'cat "$T/conns" 2>/dev/null; exit 0'
stub lsmod '[ -e "$T/net/usb0" ] && echo "g_ether 1 0"; exit 0'
stub lipc-set-prop 'case "$*" in *"useUsbForNetwork 1") [ -e "$T/nousb" ] || touch "$T/net/usb0";; *) rm -f "$T/net/usb0";; esac'
cat > "$T/us/koreader/dropbear" <<'S'
#!/bin/sh
echo "$PWD $*" >> "$T/ssh"
[ -e "$T/nossh" ] && exit 1
while [ $# -gt 0 ]; do [ "$1" = -P ] && P="$2"; shift; done
"$T/dropbear-process" 60 > /dev/null 2>&1 &
echo $! > "$P"
S
chmod +x "$T/us/koreader/dropbear"
cp /bin/sleep "$T/dropbear-process"
export T PATH="$B:$PATH" INKTOP_TEST=1 INKTOP_BASE="$T/us" INKTOP_RUN="$T/run" INKTOP_SYSNET="$T/net" INKTOP_MODULES="$T/mod"
run() { $SH kindle/inktop/connect.sh "$@"; }
bad=0; ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi; }

ok "starts off" '[ "$(run status)" = off ]'
run on; ok "refuses without a USB network driver" '[ $? -ne 0 ] || [ "$(run status)" = off ] && grep -q g_ether "$T/screen"'
touch "$T/mod/g_ether.ko"
run on; ok "refuses without a laptop key" '[ "$(run status)" = off ] && grep -q "No laptop" "$T/screen"'
echo "ssh-ed25519 AAAA test" > "$T/us/inktop/ssh/settings/SSH/authorized_keys"
touch "$T/nousb"; run on; ok "goes back to drive when the network fails" '[ "$(run status)" = off ]'; rm "$T/nousb"
touch "$T/nossh"; run on; ok "goes back to drive when SSH fails" '[ "$(run status)" = off ]'; rm "$T/nossh"
touch "$T/noaddr"; run on; ok "goes back to drive without an address" '[ "$(run status)" = off ]'; rm "$T/noaddr"
: > "$T/ssh"; : > "$T/fw"
run toggle; ok "toggle turns on" '[ "$(run status)" = on ]'
ok "no passwords, cable address only" 'grep -q -- "-s -p 192.168.15.244:22" "$T/ssh"'
ok "runs where KOReader's server finds the key" 'grep -q "inktop/ssh " "$T/ssh"'
ok "firewall opens usb0 only" '! grep -v usb0 "$T/fw" | grep -q .'
run toggle; ok "toggle turns off" '[ "$(run status)" = off ] && ! [ -e "$T/run/inktop-ssh.pid" ]'
ok "firewall rules are removed" '[ "$(grep -c -- -I "$T/fw")" = "$(grep -c -- -D "$T/fw")" ]'
echo "tcp 0 0 192.168.15.244:22 192.168.15.201:5000 ESTABLISHED" > "$T/conns"
run on; /bin/sleep 5; ok "stays on while someone is connected" '[ "$(run status)" = on ]'
rm "$T/conns"; /bin/sleep 5; ok "turns itself off when nobody is connected" '[ "$(run status)" = off ]'
exit $bad
