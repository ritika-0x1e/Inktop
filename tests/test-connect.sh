#!/bin/sh
# Runs Remote on a computer: real SSH logins, with stand-ins for the Kindle's own commands and system files.
# It checks the scripts' logic, not a real Kindle.
# First, once: tests/build-dropbear.sh /an/empty/folder. It builds the original Dropbear into tools/laptop/
# Usage: INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-connect.sh [part]
# INKTOP_TEST_DROPBEAR=/folder with KOReader's version of dropbear and dbclient, for the part fallback. Without it that part is left out.
# INKTOP_TEST_KOREADER=1: KOReader's folder is there in the other parts too, with programs that must not be used.
# Parts: refuse login keys fallback ask cable fail watch limit values end wake guard stuck lock taps files short page. No name runs all, side by side. page opens Remote's page in a nested screen.

cd "$(dirname "$0")/.." || exit 1
OWN="${INKTOP_TEST_TOOLS:-$PWD/tools/laptop}"; KO="$INKTOP_TEST_DROPBEAR"
for p in dropbear dropbearkey scp; do [ -x "$OWN/$p" ] || { echo "$OWN/$p is missing. Run tests/build-dropbear.sh first"; exit 1; }; done

PARTS="values watch guard stuck fallback fail lock end login keys ask cable limit wake page refuse short taps files"
[ -x "$INKTOP_TEST_LUAJIT" ] || { echo "Set INKTOP_TEST_LUAJIT to a luajit program"; exit 1; }
if [ -z "$1" ]; then
    OUT="$(mktemp -d)"; bad=0; export OUT
    # Twelve at once: more would keep the computer so busy that the limits of a few seconds in here, and the other tests' taps, get lost.
    # The longest part takes about 100 seconds. One that hangs is stopped, and its name and what it said so far are shown.
    printf '%s\n' $PARTS | xargs -P 12 -I '{}' sh -c 'timeout -k 40 240 sh "$1" "$2" < /dev/null > "$OUT/$2" 2>&1; echo $? > "$OUT/$2.code"' sh "$0" '{}'
    for p in $PARTS; do
        result="$(cat "$OUT/$p.code" 2>/dev/null)"
        [ "$result" = 0 ] || { bad=1; echo "part $p failed" >> "$OUT/$p"; }
        case $result in 124 | 137) echo "FAIL $p took longer than 240 seconds and was stopped" >> "$OUT/$p" ;; esac
    done
    for p in $PARTS; do echo "-- $p"; cat "$OUT/$p"; done
    rm -rf "$OUT"; exit $bad
fi

case "$1" in refuse) N=1 ;; login) N=2 ;; fail) N=3 ;; watch) N=4 ;; files) N=5 ;; page) N=6 ;; ask) N=7 ;; cable) N=8 ;; short) N=9 ;; limit) N=10 ;; guard) N=11 ;; lock) N=12 ;; end) N=13 ;; wake) N=14 ;; stuck) N=15 ;; taps) N=16 ;; values) N=17 ;; keys) N=18 ;; fallback) N=19 ;; *) echo "No part named $1"; exit 1 ;; esac
P=$((22020 + N)); AP=$((22040 + N)); IP="127.0.7.$N"; CABLE="127.0.8.$N"; ME="$(id -un)"
SH="${TEST_SH:-dash}"                                  # not busybox: its built-in commands would bypass the stand-ins
T="$(mktemp -d)"; B="$T/bin"; US="$T/us"; IK="$US/inktop"
export T IP HOME="$T/home"
mkdir "$T/real"; ln -s real "$T/link"; RUN="$(cd "$T/real" && pwd -P)/inktop-remote"       # /tmp may be a link on the Kindle
mkdir -p "$B" "$HOME" "$IK/keys" "$US/documents" "$US/system" "$IK/tools" "$T/root/etc" "$T/root/proc/device-tree" "$T/root/sys/class/udc/x"
run() { $SH "$IK/connect.sh" "$@"; }
trap 'touch "$RUN/stop" 2>/dev/null; sleep 2; run off > /dev/null 2>&1; rm -rf "$T"' EXIT
trap 'exit 1' TERM

stub() { printf '#!/bin/sh\nulimit -S -f unlimited\n%s\n' "$2" > "$B/$1"; chmod +x "$B/$1"; }
stub eips 'case "$1" in -i) echo "    xres:   $(cat "$T/xres")   yres:   1448" ;; *) echo "$*" >> "$T/painted" ;; esac'
stub lipc-get-prop 'case "$2" in driveModeState) cat "$T/drive" ;; useUsbForNetwork) cat "$T/usbnet" ;; *) cat "$T/awake" ;; esac 2>/dev/null'
stub lipc-send-event 'echo "$6" >> "$T/events"
[ "$6" = usbPlugOut ] && [ ! -e "$T/stuckcable" ] || exit 0          # only then the driver changes, as on the Kindle
N="$T/root/sys/class/net"; mkdir -p "$N"
if [ "$(cat "$T/usbnet")" = 1 ]; then mkdir -p "$N/usb0"; else rm -rf "$N/usb0" "$T/usbaddr"; ls "$T/real/inktop-remote/log" "$T/real/inktop-remote/sshd.pid" > /dev/null 2>&1; fi'
stub lipc-set-prop '[ "$3" = useUsbForNetwork ] && { cksum < "$T/us/inktop/connect.log" > "$T/log-at-switch" 2>/dev/null; echo "$4" > "$T/usbnet"; exit 0; }
[ -e "$T/nosleep" ] || echo "$4" > "$T/awake"'
stub ifconfig 'if [ "$1" = usb0 ]; then
    [ -d "$T/root/sys/class/net/usb0" ] || exit 1
    case "$2" in "") echo "usb0"; [ -e "$T/usbaddr" ] && echo "  inet addr:$(cat "$T/usbaddr")  Mask:255.255.255.0" ;; down) rm -f "$T/usbaddr" ;; *) echo "$2" > "$T/usbaddr" ;; esac
    exit 0
fi
a="$(cat "$T/addr")"; echo "wlan0  Link encap:Ethernet"; [ -n "$a" ] && echo "  inet addr:$a  Bcast:0.0.0.0  Mask:255.0.0.0"; exit 0'
# keeps the list of rules in a file; -D fails when the rule is not there, as the real one does
stub date '[ -e "$T/shift" ] && set -- -d "$(cat "$T/shift")" "$@"; exec /bin/date "$@"'
stub iwgetid 'echo "Test network"'
stub iptables 'o="$1"; shift; touch "$T/fw"
case "$o" in -I) [ -e "$T/nofw" ] && exit 1; echo "$*" >> "$T/fw" ;;
-D) [ -e "$T/stuckfw" ] && exit 1; grep -qxF -- "$*" "$T/fw" || exit 1; grep -vxF -- "$*" "$T/fw" > "$T/fw2"; mv "$T/fw2" "$T/fw" ;; esac'
cp "$OWN/dropbear" "$OWN/dropbearkey" "$OWN/scp" "$IK/tools/"; cp "$INKTOP_TEST_LUAJIT" "$IK/tools/luajit"
if [ -n "$INKTOP_TEST_KOREADER" ]; then
    mkdir -p "$US/koreader/libs"; : > "$US/koreader/libs/libz.so.1"
    for p in luajit dropbear dbclient; do printf '#!/bin/sh\necho %s >> "$T/koreader-used"\nexit 1\n' $p > "$US/koreader/$p"; chmod +x "$US/koreader/$p"; done
fi
cp kindle/inktop/connect.sh kindle/inktop/tools.sh "$IK/"; cp -r kindle/inktop/ui "$IK/"
sed "s/^PORT=.*/PORT=$P/; s/^ASK_PORT=.*/ASK_PORT=$AP/; s/^USB_ADDRESS=.*/USB_ADDRESS=$CABLE/" kindle/inktop/device.conf > "$IK/device.conf"

printf 'amzn,imx6sll-rex\0fsl,imx6sll\0' > "$T/root/proc/device-tree/compatible"
echo "Kindle 5.15.1.1 (1234 567)" > "$T/root/etc/prettyversion.txt"
printf "fsp /mnt/us fuse.fsp rw 0 0\n/dev/loop/0 /mnt/base-us vfat rw 0 0\n" > "$T/root/proc/mounts"
echo "not attached" > "$T/root/sys/class/udc/x/state"
echo 1072 > "$T/xres"; echo "$IP" > "$T/addr"; echo 0 > "$T/awake"; : > "$T/fw"; echo 0 > "$T/drive"; echo 0 > "$T/usbnet"
SCREEN="$DISPLAY"                                       # the popup must not open on the computer's own screen
export PATH="$B:$PATH" INKTOP_TEST=1 INKTOP_HOME="$IK" INKTOP_KOREADER="$US/koreader" INKTOP_TMP="$T/link" INKTOP_ROOT="$T/root" \
    INKTOP_POLL_SECONDS=1 INKTOP_PORT="$P" INKTOP_USER="$ME" \
    INKTOP_ASK_PORT="$AP" INKTOP_ASK_PAUSE=1 INKTOP_ANSWER_SECONDS=8 INKTOP_CABLE_KINDLE="$CABLE" DISPLAY=:none

bad=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; sed 's/^/     state: /' "$RUN.state"; tail -n 8 "$RUN/log" "$IK/connect.log" 2>/dev/null; fi; }
# What the page would show. "off" returns when the monitor's folder is gone, and the last state is written just after that. So wait for it a little.
soon() { tries=0; until "$@"; do tries=$((tries + 1)); [ $tries -gt 30 ] && return 1; sleep 0.1; done; }
says() { soon grep -qF -- "$1" "$RUN.state"; }
is() { soon grep -qx "state=$1" "$RUN.state"; }
wait_off() { n=0; while [ "$(run status)" = on ] && [ $n -lt "${1:-15}" ]; do sleep 1; n=$((n + 1)); done; [ "$(run status)" = off ]; }
sshds() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -cF -- "-> $RUN/dropbear"; }
askers() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -cF -- "-> $RUN/ui/luajit"; }
all_undone() { [ "$(run status)" = off ] && [ "$(sshds)" = 0 ] && [ "$(askers)" = 0 ] && [ "$(cat "$T/usbnet")" = 0 ] && [ ! -e "$T/root/sys/class/net/usb0" ] && [ ! -s "$T/fw" ] && [ "$(cat "$T/awake")" = "${1:-0}" ] && [ ! -e "$RUN" ] && soon no_locks; }
no_locks() { ! ls -d "$RUN".busy* "$RUN".gone* > /dev/null 2>&1; }
add_laptop() {
    mkdir -p "$HOME/.ssh" "$IK/keys"; [ -f "$HOME/.ssh/inktop" ] || ssh-keygen -q -t ed25519 -N "" -C first -f "$HOME/.ssh/inktop"
    cat "$HOME/.ssh/inktop.pub" >> "$IK/keys/authorized_keys"
}
trust() { mkdir -p "$HOME/.ssh"; ssh-keyscan -p "$P" -t ed25519 "$IP" 2>/dev/null | sed 's/^[^ ]* /inktop-kindle /' > "$HOME/.ssh/inktop_known_hosts"; }
laptop() { sh laptop/connect.sh "$@" < /dev/null; }

part_refuse() {
    add_laptop
    echo 800 > "$T/xres"; run on; ok "another model with the same board is refused" 'says "model has not been tested" && all_undone'; echo 1072 > "$T/xres"
    echo "Kindle 5.16.3 (1)" > "$T/root/etc/prettyversion.txt"
    run on; ok "another firmware is refused" 'says "firmware has not been tested: 5.16.3" && all_undone'
    echo "Kindle 5.15.1.1 (1)" > "$T/root/etc/prettyversion.txt"
    : > "$T/addr"; run on; ok "without Wi-Fi it says so and stops" 'says "not on Wi-Fi" && all_undone'; echo "$IP" > "$T/addr"
    echo configured > "$T/root/sys/class/udc/x/state"
    run on; ok "with the cable in a computer it does not start" 'says "cable is connected" && all_undone'
    echo "not attached" > "$T/root/sys/class/udc/x/state"
    echo 1 > "$T/drive"; run on; ok "the same when only the drive service says so" 'says "cable is connected" && all_undone'; echo 0 > "$T/drive"
    cp "$T/root/proc/mounts" "$T/m"; echo "fsp /mnt/us fuse.fsp rw 0 0" > "$T/root/proc/mounts"
    run on; ok "the same when only the storage is gone" 'says "cable is connected" && all_undone'; cp "$T/m" "$T/root/proc/mounts"
    rm -rf "$US/koreader"
    mv "$IK/tools/luajit" "$T/away"; run on; ok "without our own programs it says so" 'says "own programs is missing" && says "Install Remote again" && all_undone'; mv "$T/away" "$IK/tools/luajit"
    mv "$IK/tools/dropbear" "$T/away"; run on; ok "without our server, and without KOReader, it does not start" 'is problem && all_undone'; mv "$T/away" "$IK/tools/dropbear"
}

part_short() {  # connections shorter than the time between two looks
    add_laptop; run on; trust; run off
    INKTOP_POLL_SECONDS=3 INKTOP_IDLE_SECONDS=9 run on
    n=0; while [ $n -lt 6 ]; do sleep 2; laptop "$IP" true 2>/dev/null; n=$((n + 1)); done
    ok "short connections also keep it on" '[ "$(run status)" = on ]'; run off
}

part_login() {
    ok "starts off" '[ "$(run status)" = off ]'
    add_laptop; run on
    ok "it turns on" '[ "$(run status)" = on ]'
    ok "it tells the page the address and the Wi-Fi" 'is on && says "address=$IP" && says "wifi=Test network" && says "laptops=0"'
    ok "it listens on the Wi-Fi address only" '[ "$(netstat -ltn | grep -c ":$P ")" = 1 ] && netstat -ltn | grep -qF "$IP:$P "'
    ok "the firewall opens four rules, for wlan0, this address and the two ports" '[ "$(grep -c . "$T/fw")" = 4 ] && [ "$(grep -c "wlan0 -[ds] $IP -p tcp --[ds]port \($P\|$AP\) " "$T/fw")" = 4 ]'
    ok "it is kept awake" '[ "$(cat "$T/awake")" = 1 ]'
    trust
    ok "a laptop with a key gets in" '[ "$(laptop "$IP" echo hello 2>/dev/null)" = hello ]'
    ok "without an address the last one is used" '[ "$(laptop echo again 2>/dev/null)" = again ]'
    ok "spaces in a command arrive" '[ "$(laptop "echo a  b | wc -c" 2>/dev/null)" = 4 ]'
    echo picture > "$T/pic"; C="$HOME/.ssh/inktop_config"
    stub scp 'touch "$T/other-scp"; exit 1'; SCP="$(PATH="${PATH#*:}" command -v scp)"            # the Kindle has none of its own
    ok "scp -O copies to the Kindle" '"$SCP" -O -q -F "$C" "$T/pic" "inktop:$T/pic-scp" && cmp -s "$T/pic" "$T/pic-scp"'
    ok "and back, a folder too" 'mkdir "$T/dir" && cp "$T/pic" "$T/dir/a b" && "$SCP" -O -q -r -F "$C" "inktop:$T/dir" "$T/dir2" && cmp -s "$T/pic" "$T/dir2/a b"'
    ok "with our own scp" '[ ! -e "$T/other-scp" ]'
    ok "scp without -O says what to do" '! "$SCP" -s -q -F "$C" "$T/pic" "inktop:$T/pic-new" 2> "$T/err" && grep -q "use scp with -O" "$T/err" && [ ! -e "$T/pic-new" ]'
    ssh-keygen -q -t ed25519 -N "" -f "$T/other"
    ok "a laptop that was not allowed is refused by SSH" '! ssh -i "$T/other" -o BatchMode=yes -p "$P" -o UserKnownHostsFile="$HOME/.ssh/inktop_known_hosts" -o HostKeyAlias=inktop-kindle -F /dev/null -o IdentitiesOnly=yes "$ME@$IP" true 2> "$T/err" && grep -q "Permission denied" "$T/err"'
    ok "passwords are not offered" 'ssh -v -F "$C" -o PubkeyAuthentication=no -o PasswordAuthentication=yes -o BatchMode=yes inktop true 2>&1 < /dev/null | grep "can continue" | grep -v password | grep -q publickey'
    for w in password keyboard-interactive none; do
        printf '#!/bin/sh\ntouch "$T/asked-for-password"; echo\n' > "$T/askpass"; chmod +x "$T/askpass"
        SSH_ASKPASS="$T/askpass" SSH_ASKPASS_REQUIRE=force ssh -F /dev/null -p "$P" -o UserKnownHostsFile="$HOME/.ssh/inktop_known_hosts" -o HostKeyAlias=inktop-kindle \
            -o PreferredAuthentications=$w -o PubkeyAuthentication=no "$ME@$IP" echo entered > "$T/out" 2> "$T/err" < /dev/null
        ok "a login with $w is refused" '! grep -q entered "$T/out" && grep -q "Permission denied (publickey)" "$T/err" && [ ! -e "$T/asked-for-password" ]'
    done
    ok "and the server says -s, and has no code for passwords" 'tr "\0" " " < "/proc/$(cat "$RUN/sshd.pid")/cmdline" | grep -q " -s " && ! grep -q "Password auth succeeded" "$RUN/dropbear"'
    laptop "$IP" true 2>/dev/null
    laptop "sleep 987$N" 2>/dev/null & sleep 2
    ok "a session is open" '[ "$(sshds)" = 2 ] && pgrep -f "sleep 987$N" > /dev/null'
    sleep 1; ok "it counts one laptop, and no end time meanwhile" 'says "laptops=1" && grep -qx "ends=" "$RUN.state"'
    run off
    ok "it turns off, sessions and their programs too" 'all_undone && ! pgrep -xf "sleep 987$N" > /dev/null'
    ok "off, without a reason, because it was asked" 'is off && grep -qx "reason=" "$RUN.state"'
    ok "the log is kept" 'grep -q "turning off" "$IK/connect.log"'
    cp "$IK/keys/dropbear_ed25519_host_key" "$T/key1"; echo 1 > "$T/awake"; run on
    ok "the Kindle keeps its key" 'cmp -s "$T/key1" "$IK/keys/dropbear_ed25519_host_key" && [ "$(laptop "$IP" echo hi 2>/dev/null)" = hi ]'
    run off; ( run on & run on & wait )
    ok "two starts at once end on, with one server" '[ "$(run status)" = on ] && [ "$(sshds)" = 1 ] && [ "$(askers)" = 1 ] && [ "$(grep -c . "$T/fw")" = 4 ]'
    ( run off & run off & wait )
    ok "two stops at once end off, with the earlier sleep setting back" 'all_undone 1'
    echo 0 > "$T/awake"; rm "$IK/keys/dropbear_ed25519_host_key"; run on
    ok "another device at that address is refused" '! laptop "$IP" true 2> "$T/err" && grep -q "IDENTIFICATION HAS CHANGED\|verification failed" "$T/err"'
}

part_keys() {  # the Kindle's own key, and who may change what
    add_laptop; run on
    ok "the first start makes a key of the same kind as before" '[ "$(wc -c < "$IK/keys/dropbear_ed25519_host_key")" = 83 ]'
    shown="$(sed -n "s/.*ask.lua $IP $AP \([^ ]*\) .*/\1/p" <<L
$(for p in $(pgrep -f "ask.lua $IP"); do tr "\0" " " < /proc/$p/cmdline; echo; done)
L
)"
    trust; ok "the key that new laptops are shown is the server's" '[ -n "$shown" ] && grep -qF "$shown" "$HOME/.ssh/inktop_known_hosts"'
    ok "nothing in the log names this device" '! grep -q "Public key portion\|$(hostname)" "$RUN/log"'; run off

    # Every file on the Kindle's drive is open to all, and nothing keeps new files from being so either
    chmod 777 "$IK/keys" "$IK/tools"; chmod 666 "$IK"/keys/*; chmod 777 "$IK"/tools/*
    ( umask 000; run on )
    ok "with open files on the drive, a login works" '[ "$(laptop "$IP" echo hi 2>/dev/null)" = hi ]'
    ok "because the copy is only for its owner" '[ "$(stat -c %a "$RUN")" = 700 ] && [ -z "$(find "$RUN" ! -type l ! -name sshd.pid -perm /077)" ]'
    ok "what a laptop makes has the usual rights" 'laptop "$IP" "umask" 2>/dev/null | grep -qx "0*"'
    key="$(cut -d" " -f2 "$HOME/.ssh/inktop.pub")"; rm "$IK/keys/authorized_keys"
    ( umask 000; run off; run on; sh "$RUN/connect.sh" decide z "$key" 1 & n=0; until [ -e "$RUN/request" ] || [ $n -gt 60 ]; do sleep 0.1; n=$((n + 1)); done; run answer always; wait $! ) > /dev/null
    ok "a list that was changed while on still counts" '[ "$(laptop "$IP" echo hi 2>/dev/null)" = hi ]'
    chmod 666 "$RUN/settings/SSH/authorized_keys"
    ok "a list that others could change does not" '! laptop "$IP" echo hi 2>/dev/null | grep -qx hi && grep -q "must be owned by user or root" "$RUN/log"'
    ok "KOReader's programs were not used" '[ ! -e "$T/koreader-used" ] && says "server=" && ! says "server=koreader"'
    run off; ok "off ends all of it" all_undone
}

part_fallback() {  # for one version: KOReader's server, when ours does not work
    [ -x "$KO/dropbear" ] && [ -x "$KO/dbclient" ] || { echo "     not tested here: the fallback. It needs INKTOP_TEST_DROPBEAR"; return; }
    add_laptop; run on; trust; run off; cp "$IK/keys/dropbear_ed25519_host_key" "$T/key1"
    mkdir -p "$US/koreader/libs"; cp "$KO/dropbear" "$KO/dbclient" "$US/koreader/"
    Z="$(ldd "$KO/dropbear" | sed -n 's/.*libz.* => \([^ ]*\).*/\1/p')"; cp "${Z:-/dev/null}" "$US/koreader/libs/libz.so.1"; Q="$IK/tools/dropbear"
    works() { ok "$1: KOReader's is used, with the same key" 'is on && says "server=koreader" && grep -q "KOReader.s SSH server is used" "$RUN/log" && [ "$(sshds)" = 1 ] && cmp -s "$T/key1" "$IK/keys/dropbear_ed25519_host_key" && [ "$(laptop "$IP" echo hi 2>/dev/null)" = hi ]'; }
    run on; ok "while ours works, KOReader's is left alone" 'is on && ! says "server=koreader" && ! cmp -s "$RUN/dropbear" "$KO/dropbear"'; run off
    echo "not a program" > "$Q"; run on; works "a server that cannot run"
    SSH_ASKPASS=/bin/true SSH_ASKPASS_REQUIRE=force ssh -F /dev/null -p "$P" -o UserKnownHostsFile="$HOME/.ssh/inktop_known_hosts" -o HostKeyAlias=inktop-kindle -o PubkeyAuthentication=no "$ME@$IP" echo entered > "$T/out" 2>&1 < /dev/null
    ok "without a password there too" '! grep -q entered "$T/out" && grep -q "Permission denied (publickey)" "$T/out"'
    laptop "sleep 987$N" 2>/dev/null & sleep 2; run off; ok "off ends it too" 'all_undone && ! pgrep -xf "sleep 987$N" > /dev/null'
    rm "$Q"; INKTOP_LIMIT_SECONDS=15 run on; works "a server that is missing"; ok "the time limit holds for it" 'wait_off 25 && says "on for 2 hours" && all_undone'
    # one that listens and says nothing
    cat > "$T/silent.c" <<'C'
#include <arpa/inet.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
int main(int n, char **a) {
    struct sockaddr_in s = { 0 }; char *pid = 0; int one = 1, f = socket(AF_INET, SOCK_STREAM, 0);
    s.sin_family = AF_INET;
    for (int i = 1; i < n - 1; i++) {
        if (!strcmp(a[i], "-P")) pid = a[i + 1];
        if (!strcmp(a[i], "-p")) { char *c = strchr(a[i + 1], ':'); *c = 0; s.sin_addr.s_addr = inet_addr(a[i + 1]); s.sin_port = htons(atoi(c + 1)); *c = ':'; }
    }
    setsockopt(f, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    if (bind(f, (void *)&s, sizeof s) || listen(f, 5)) return 1;
    FILE *p = fopen(pid, "w"); fprintf(p, "%d\n", getpid()); fclose(p);
    for (;;) pause();
}
C
    gcc -o "$Q" "$T/silent.c" && run on && works "a server that says nothing"; run off
    echo "not a program" > "$Q"; echo "not a program" > "$IK/tools/dropbearkey"; rm "$IK/keys/dropbear_ed25519_host_key" "$HOME/.ssh/inktop_known_hosts"; run on
    cp "$IK/keys/dropbear_ed25519_host_key" "$T/key1"; trust; works "without a key"; run off
    rm -r "$US/koreader"; run on; ok "without KOReader it says so and stops" 'is problem && says "SSH server does not work here" && all_undone'
}

part_fail() {
    add_laptop
    touch "$T/nosleep"; run on; ok "it stops when it cannot stay awake" 'says "kept awake" && all_undone'; rm "$T/nosleep"
    : > "$T/awake"; run on; ok "it stops when the sleep setting cannot be read" 'says "kept awake" && [ "$(run status)" = off ] && [ "$(sshds)" = 0 ]'; echo 0 > "$T/awake"
    touch "$T/nofw"; run on; ok "it stops when the firewall does not open" 'says "firewall could not" && all_undone'; rm "$T/nofw"
    echo 192.0.2.77 > "$T/addr"; run on; ok "it stops when SSH cannot use the address" 'says "SSH server did not start" && all_undone'; echo "$IP" > "$T/addr"
    echo broken > "$T/k"; cp "$IK/keys/dropbear_ed25519_host_key" "$T/good"; cp "$T/k" "$IK/keys/dropbear_ed25519_host_key"
    run on; ok "a damaged Kindle key is noticed" 'says "own key could not" && all_undone'; cp "$T/good" "$IK/keys/dropbear_ed25519_host_key"
    run on; touch "$T/stuckfw"; run off
    ok "it admits what it could not undo" 'is problem && says "could not be undone: firewall" && says "Restart the Kindle"'
    rm "$T/stuckfw"; run off; ok "a later try finishes the job" 'is off && all_undone'
    run on; kill -KILL "$(cat "$RUN/monitor.pid")"
    run off; ok "after a crash, off cleans up the rest" 'is off && says "stopped by itself" && all_undone'
    run on; kill -KILL "$(cat "$RUN/monitor.pid")"; run on
    ok "after a crash, on cleans up and starts again" 'is on && [ "$(run status)" = on ] && [ "$(sshds)" = 1 ]'
}

part_watch() {
    add_laptop; run on; trust
    echo 127.0.7.99 > "$T/addr"; ok "a new address turns it off" 'wait_off && says "address changed" && all_undone'; echo "$IP" > "$T/addr"
    run on; : > "$T/addr"; ok "losing Wi-Fi turns it off" 'wait_off && says "Wi-Fi was lost" && all_undone'; echo "$IP" > "$T/addr"
    run on; laptop "$IP" "sleep 60" 2>/dev/null & sleep 6; before="$(cksum "$IK/connect.log")"
    echo configured > "$T/root/sys/class/udc/x/state"
    ok "the cable in a computer turns it off" 'wait_off && says "cable was connected" && all_undone'
    ok "and nothing is written to the drive then" '[ "$before" = "$(cksum "$IK/connect.log")" ]'
    echo "not attached" > "$T/root/sys/class/udc/x/state"
    INKTOP_IDLE_SECONDS=5 run on; laptop "$IP" "sleep 9" 2>/dev/null & sleep 8
    ok "it stays on while somebody is connected" '[ "$(run status)" = on ]'
    sleep 4; ok "the count starts when the last session ends" '[ "$(run status)" = on ]'
    ok "then it turns itself off" 'wait_off 10 && says "No laptop was connected" && all_undone'
    # A laptop that changes networks says no goodbye. Pausing one end looks the same to the other.
    INKTOP_CHECK_SECONDS=1 INKTOP_IDLE_SECONDS=5 run on; laptop "$IP" "sleep 61" 2>/dev/null & sleep 3
    gone="$(pgrep -f "ssh -E .*$HOME/.ssh/inktop_config" | tail -n 1)"
    ok "a laptop is connected before it disappears" 'says "laptops=1" && [ -n "$gone" ]'; kill -STOP "$gone"
    ok "a laptop that disappeared does not keep it on" 'wait_off 25 && says "No laptop was connected" && all_undone'; kill -KILL "$gone"
    run on; laptop "$IP" "sleep 62" 2> "$T/err" & job=$!; sleep 3
    server="$(cat "$RUN/sshd.pid")"; session="$(ls -l /proc/[0-9]*/exe 2>/dev/null | grep -F -- "-> $RUN/dropbear" | sed 's#.*/proc/\([0-9]*\)/exe.*#\1#' | grep -vx "$server")"
    kill -STOP $session; n=0; while kill -0 $job 2>/dev/null && [ $n -lt 30 ]; do sleep 1; n=$((n + 1)); done
    ok "a terminal that lost the Kindle ends within 25 seconds and says why" '[ $n -ge 5 ] && [ $n -le 25 ] && grep -q "same Wi-Fi as the Kindle" "$T/err"'
    kill -CONT $session 2>/dev/null; run off
}

part_ask() {
    # Two laptops: the first asks, the second has its own home folder. The popup cannot open here, so a terminal answers.
    new() { ( export HOME="$1"; shift; mkdir -p "$HOME"; echo y | setsid sh laptop/connect.sh "$@" ) 2>&1; }
    asking() { n=0; until [ -e "$RUN/request" ] || [ $n -gt 60 ]; do sleep 0.1; n=$((n + 1)); done; }
    wants() { asking; sed -n "s/^$1=//p" "$RUN/request"; }
    A="$T/a"; Z="$T/z"
    run on; ok "it starts without any laptop" 'is on && [ "$(askers)" = 1 ]'
    ok "it listens for new laptops on the Wi-Fi address only" '[ "$(netstat -ltn | grep -c ":$AP ")" = 1 ] && netstat -ltn | grep -qF "$IP:$AP "'
    ok "answering when nobody asks says so" '! run answer once > "$T/o" && grep -q "No laptop is asking" "$T/o"'

    new "$A" "$IP" echo in > "$T/o" & code="$(wants code)"; run answer once > /dev/null; wait $!
    ok "allow once lets it in" 'grep -qx in "$T/o" && grep -q "Allowed once" "$T/o"'
    ok "both sides show the same 6-digit code" '[ ${#code} = 6 ] && grep -q "Code: $(echo "$code" | sed "s/.../& /")$" "$T/o"'
    ok "allow once is not kept" '! grep -q . "$IK/keys/authorized_keys" && ! grep -q once "$RUN/settings/SSH/authorized_keys"'
    new "$A" "$IP" echo again > "$T/o" & code2="$(wants code)"; run answer deny > /dev/null; wait $!
    ok "the next time it asks again, and deny keeps it out" 'grep -q "Not allowed" "$T/o" && ! grep -qx again "$T/o"'
    ok "with another code" '[ -n "$code2" ] && [ "$code" != "$code2" ]'

    sleep 1.5; new "$A" "$IP" echo in > "$T/o" & asking; run answer always > /dev/null; wait $!
    ok "always allow lets it in" 'grep -qx in "$T/o"'
    ok "and is kept, once, with its name" '[ "$(grep -c "^ssh-ed25519 .* $(hostname | cut -c1-32)$" "$IK/keys/authorized_keys")" = 1 ]'
    ok "then it does not ask again" '[ "$(new "$A" "$IP" echo quiet)" = quiet ]'
    ok "scp works for it" 'echo x > "$T/x" && scp -O -q -F "$A/.ssh/inktop_config" "$T/x" "inktop:$T/x2" && cmp -s "$T/x" "$T/x2"'
    run off; run on; ok "also after Remote was off" '[ "$(new "$A" "$IP" echo quiet)" = quiet ]'

    # allow once, by hand, to try to use it twice
    K="$Z/.ssh/inktop"; mkdir -p "$Z/.ssh"; ssh-keygen -q -t ed25519 -N "" -f "$K"; cp "$A/.ssh/inktop_known_hosts" "$Z/.ssh/"
    key="$(cut -d" " -f2 "$K.pub")"
    S="ssh -i $K -F /dev/null -o IdentitiesOnly=yes -o BatchMode=yes -o HostKeyAlias=inktop-kindle -o UserKnownHostsFile=$Z/.ssh/inktop_known_hosts -p $P $ME@$IP"
    allow_once() { sh "$RUN/connect.sh" decide z "$key" 123456 > "$T/d" & asking; run answer once > /dev/null; wait $!; }
    allow_once; $S -M -S "$T/mux" "sleep 6" 2>/dev/null & sleep 1.5
    ok "a second connection does not get in with one permission" '! $S "echo twice" 2>/dev/null | grep -q twice'
    ok "but a second session in the same connection does" '[ "$(ssh -S "$T/mux" "$ME@$IP" "echo same" 2>/dev/null)" = same ]'
    kill $! 2>/dev/null; wait $! 2>/dev/null
    allow_once; ok "files can be copied with allow once" 'scp -O -q -o IdentitiesOnly=yes -i "$K" -F /dev/null -o BatchMode=yes -o HostKeyAlias=inktop-kindle -o UserKnownHostsFile="$Z/.ssh/inktop_known_hosts" -P "$P" "$T/x" "$ME@$IP:$T/x3" 2>/dev/null && cmp -s "$T/x" "$T/x3"'
    allow_once; ok "no ports can be forwarded with allow once" '! $S -o ExitOnForwardFailure=yes -R 22999:127.0.0.1:1 true 2>/dev/null'
    printf "%s\n" "$key" | grep -q . ; sh "$RUN/connect.sh" decide z "$key" 1 > "$T/d"
    ok "no answer means deny" 'grep -qx denied "$T/d"'
    ok "a broken key is refused without asking" '[ "$(sh "$RUN/connect.sh" decide z "AAAA\$(id)" 1)" = denied ]'

    $S true 2>/dev/null; HOME="$A" sh laptop/connect.sh "$IP" "sleep 987$N" < /dev/null 2>/dev/null & sleep 1.5
    run remove "$(cut -d" " -f2 "$A/.ssh/inktop.pub")"; sleep 0.5
    ok "removing a laptop ends its session" '! pgrep -xf "sleep 987$N" > /dev/null'
    ok "and takes it off the list" '! grep -q . "$IK/keys/authorized_keys"'
    new "$A" "$IP" echo in > "$T/o" & asking; run answer deny > /dev/null; wait $!
    ok "it has to ask again" 'grep -q "Code: " "$T/o" && ! grep -qx in "$T/o"'

    sleep 1.5; for junk in "" "hello" "inktop 1 zz" "inktop 1 $(printf %064d 0)"; do
        printf "%s\n%s\n" "$junk" "$(printf %032d 0) $key name';id;'" | timeout 3 bash -c "exec 3<>/dev/tcp/$IP/$AP; cat >&3; cat <&3" > "$T/bad" 2>/dev/null
        tail -n 1 "$T/bad" | grep -qx bad || echo "not refused: $junk" >> "$T/badlist"
    done
    ok "nonsense is refused, without a popup" '[ ! -e "$T/badlist" ] && [ ! -e "$RUN/request" ]'
    kill -KILL $(ls -l /proc/[0-9]*/exe 2>/dev/null | grep -F -- "-> $RUN/ui/luajit" | sed "s#.*/proc/\([0-9]*\)/exe.*#\1#"); sleep 5
    ok "if that part dies, it is started again" '[ "$(askers)" = 1 ]'
    printf "inktop-kindle ssh-ed25519 %s\n" "$key" > "$A/.ssh/inktop_known_hosts"
    ok "another Kindle at that address is refused before anything is asked" 'new "$A" "$IP" true | grep -q "not the Kindle this laptop knows" && [ ! -e "$RUN/request" ]'
    run off; ok "off ends all of it" 'is off && all_undone'
}

part_cable() {
    add_laptop; NET="$T/net"; mkdir -p "$NET/enx1"; echo ee:49:00:00:00:00 > "$NET/enx1/address"
    stub nmcli 'echo "$*" >> "$T/nmcli"; exit 0'
    run on cable; echo configured > "$T/root/sys/class/udc/x/state"
    ok "the cable becomes a network" 'is on && says "link=cable" && [ "$(cat "$T/usbnet")" = 1 ] && [ "$(cat "$T/usbaddr")" = "$CABLE" ]'
    ok "it listens on the cable only, not on Wi-Fi" '[ "$(netstat -ltn | grep -c ":\($P\|$AP\) ")" = 2 ] && ! netstat -ltn | grep -qF "$IP:"'
    ok "with firewall rules for the cable" '[ "$(grep -c "usb0 -[ds] $CABLE " "$T/fw")" = 4 ]'
    IP="$CABLE" trust
    ok "the cable's network is only for this user, so no administrator is needed" 'INKTOP_NET="$NET" laptop cable true 2>/dev/null; grep "connection add" "$T/nmcli" | grep -qF "connection.permissions user:$ME "'
    ok "the laptop connects with the word cable" '[ "$(INKTOP_NET="$NET" laptop cable echo over 2>/dev/null)" = over ] && grep -q "connection up inktop ifname enx1" "$T/nmcli"'
    ok "a connected computer does not turn it off" 'sleep 3; [ "$(run status)" = on ]'
    : > "$T/addr"; ok "nor does losing Wi-Fi" 'sleep 3; [ "$(run status)" = on ]'; echo "$IP" > "$T/addr"
    echo 192.0.2.5 > "$T/usbaddr"; sleep 3
    ok "it takes its address back" '[ "$(run status)" = on ] && [ "$(cat "$T/usbaddr")" = "$CABLE" ]'
    INKTOP_NET="$NET" laptop cable "sleep 60" 2>/dev/null & sleep 1.5; : > "$T/events"; run off
    ok "off makes it a drive again" 'is off && all_undone && grep -q usbPlugOut "$T/events"'
    ok "and the page says to plug the cable in again" 'says "replug=1"'
    ok "and nothing is written to the drive after the switch" '[ "$(cat "$T/log-at-switch")" = "$(cksum < "$IK/connect.log")" ]'
    echo "not attached" > "$T/root/sys/class/udc/x/state"
    echo configured > "$T/root/sys/class/udc/x/state"; run on cable
    ok "it does not start while a computer has the drive" 'is problem && says "cable is connected" && all_undone'
    echo "not attached" > "$T/root/sys/class/udc/x/state"
    touch "$T/stuckcable"; run on cable
    ok "it says so when the cable does not switch" 'is problem && says "could not be made a network" && all_undone'; rm "$T/stuckcable"
    run on cable; run off; ok "but not when the cable is out" 'is off && grep -qx "replug=" "$RUN.state"'
    run on cable; touch "$T/stuckcable"; run off
    ok "it admits when the drive did not come back" 'is problem && says "could not be undone: cable" && says stuck=1'
    rm "$T/stuckcable"; run off; ok "a later try finishes the job" 'is off && all_undone'
    echo "${CABLE%.*}.99" > "$T/addr"; run on cable
    ok "it does not start when Wi-Fi uses the same addresses" 'is problem && says "same addresses" && all_undone'; echo "$IP" > "$T/addr"
}

end() { sed -n "s/^until=//p" "$RUN.state"; }
now() { cut -d. -f1 /proc/uptime; }
part_limit() {  # on for a limited time, whatever happens
    add_laptop; run on; trust
    ok "without a settings file it is 2 hours" 'soon grep -q "^until=" "$RUN.state" && left=$(($(end) - $(now))) && [ $left -gt 7170 ] && [ $left -le 7200 ]'; run off
    printf 'remote_minutes=60\r\n' > "$IK/settings.conf"; run on; ok "a file edited on Windows is understood" 'left=$(($(end) - $(now))) && [ $left -gt 3570 ] && [ $left -le 3600 ]'; run off; rm "$IK/settings.conf"

    export INKTOP_LIMIT_SECONDS=8
    run on; e="$(end)"; ok "idle: it closes at the end" 'wait_off 20 && says "reason=Remote was on for 2 hours and turned off." && all_undone && [ $(($(now) - e)) -le 9 ]'
    INKTOP_LIMIT_SECONDS=30 run on; e="$(end)"; run off; sleep 1; INKTOP_LIMIT_SECONDS=30 run on; ok "off and on again starts anew" '[ "$(end)" -gt "$e" ]'; run off
    INKTOP_LIMIT_SECONDS=40 INKTOP_IDLE_SECONDS=4 run on; ok "nobody connected: the earlier end still counts" 'wait_off 15 && says "No laptop was connected" && all_undone'
}

part_values() {
    add_laptop
    wrong=""; for v in 5 05 0 -5 121 1000 99999999999 abc "" "12x" "1 ;reboot"; do
        printf 'reader=verso\nremote_minutes=%s\nother=1\n' "$v" > "$IK/settings.conf"; want=120; [ "$v" = 5 ] && want=5
        run on; soon grep -q "^until=" "$RUN.state"; left=$((($(end) - $(now) + 59) / 60)); [ "$left" = "$want" ] || wrong="$wrong '$v' gave $left;"; run off
    done
    ok "5 minutes count, and a wrong value or more than 120 means 120 $wrong" '[ -z "$wrong" ]'
}

part_end() {  # the end comes whatever a laptop does
    add_laptop; run on; trust; run off; export INKTOP_LIMIT_SECONDS=17            # turning on takes about 5 of them, 10 when busy
    INKTOP_LIMIT_SECONDS=22 run on; e="$(end)"; laptop "$IP" "sleep 971" 2>/dev/null & sleep 2; laptop "$IP" true 2>/dev/null; run on; sleep 1
    ok "a session, another login and Turn on while it is on do not move the end" '[ "$(run status)" = on ] && [ -n "$e" ] && [ "$(end)" = "$e" ] && says "laptops=1"'
    ok "an open session: it closes all the same" 'wait_off 25 && says "on for 2 hours" && all_undone && ! pgrep -xf "sleep 971" > /dev/null && [ $(($(now) - e)) -le 9 ]'
    run on; mkfifo "$T/pipe"; C="$HOME/.ssh/inktop_config"; ( while :; do echo data; sleep 0.1; done | timeout 40 ssh -F "$C" inktop "cat > $T/copied" 2>/dev/null; echo ended > "$T/copy-end" ) & sleep 2
    ok "during a copy" '[ -s "$T/copied" ] && wait_off 25 && all_undone && soon test -e "$T/copy-end"'
    run on; e="$(end)"; echo "+3 hours" > "$T/shift"; sleep 2; ok "a clock set ahead does not end it early" '[ "$(run status)" = on ] && [ "$(end)" = "$e" ]'
    echo "-5 hours" > "$T/shift"; ok "nor does one set back make it longer" 'wait_off 20 && says "on for 2 hours" && all_undone && [ $(($(now) - e)) -le 9 ]'; rm "$T/shift"
}

part_wake() {
    add_laptop; run on; trust; run off; export INKTOP_LIMIT_SECONDS=17; C="$HOME/.ssh/inktop_config"
    # Sleep: everything of ours stands still, and the end passes. A login right after waking, before anything of ours has run again.
    run on; m="$(cat "$RUN/monitor.pid")"; w="$(cat "$RUN/watcher.pid")"
    ok "before the end a login works" '[ "$(laptop "$IP" echo early 2>/dev/null)" = early ]'
    kill -STOP $m $w; sleep 18
    ok "after the end no login works, although nothing has closed yet" '[ "$(sshds)" -ge 1 ] && ! laptop "$IP" echo late 2> "$T/err" | grep -q late && grep -q "Remote has turned off" "$T/err"'
    ok "and no copy" '! scp -O -q -F "$C" "$T/xres" "inktop:$T/late" 2>/dev/null && ! [ -e "$T/late" ]'
    ok "and a new laptop is refused without asking" '[ "$(sh "$RUN/connect.sh" decide z "$(cut -d" " -f2 "$HOME/.ssh/inktop.pub")" 1)" = denied ]'
    kill -CONT $m $w; ok "then it closes" 'wait_off 20 && says "on for 2 hours" && all_undone'
}

closed() { n=0; while [ -e "$RUN" ] && [ $n -lt "$1" ]; do sleep 1; n=$((n + 1)); done; [ ! -e "$RUN" ]; }
part_guard() {  # the two background parts look after each other
    add_laptop; run on; trust; run off
    run on; laptop "$IP" "sleep 972" 2>/dev/null & sleep 2; kill -KILL "$(cat "$RUN/monitor.pid")"
    ok "the monitor dies: the watcher closes everything" 'closed 15 && says "stopped by itself" && is off && all_undone && ! pgrep -xf "sleep 972" > /dev/null'
    run off; ok "a later off keeps the reason" 'says "stopped by itself"'
    run on; w="$(cat "$RUN/watcher.pid")"; kill -KILL "$w"; ok "the watcher dies: the monitor closes everything" 'closed 15 && says "stopped by itself" && all_undone'
    run on; kill -KILL "$(cat "$RUN/monitor.pid")"; kill -KILL "$(cat "$RUN/watcher.pid")"
    ok "both die: no login works any more" '! laptop "$IP" echo late 2>/dev/null | grep -q late'; run off; ok "and off cleans up" 'is off && all_undone'
    run on; w="$(cat "$RUN/watcher.pid")"; run off; run on; ok "off and on at once: only the new watcher is left" 'sleep 3; [ ! -d "/proc/$w" ] && [ "$(pgrep -fc "$RUN/connect.sh watcher")" = 1 ] && [ "$(run status)" = on ]'
    run off; sleep 3; ok "after off no background part is left" '! pgrep -f "$RUN/connect.sh" > /dev/null'
    printf '%s\nno-pty %s\n# a note\n' "$(cat "$HOME/.ssh/inktop.pub")" "$(cat "$HOME/.ssh/inktop.pub" | sed s/first/second/)" > "$IK/keys/authorized_keys"
    cp "$IK/keys/authorized_keys" "$T/list"; run on
    ok "every key in the server's copy asks first, the saved list is as it was" '[ "$(grep -c "connect.sh login" "$RUN/settings/SSH/authorized_keys")" = 2 ] && cmp -s "$T/list" "$IK/keys/authorized_keys"'
    laptop "$IP" "exit 7" 2>/dev/null; code=$?; ok "the exit code of a command is as before ($code)" '[ $code = 7 ]'
    got="$(laptop "$IP" 'echo "x$SSH_ORIGINAL_COMMAND"' 2>/dev/null)"; ok "its environment too ($got)" '[ "$got" = x ]'
    { sleep 2; echo 'echo shell-$((6*7)); exit'; sleep 2; } | timeout 20 ssh -tt -F "$HOME/.ssh/inktop_config" inktop > "$T/shell" 2>&1
    ok "and a login shell" 'grep -q shell-42 "$T/shell" || ! tail -n 5 "$T/shell"'
    run off
}

part_stuck() {  # a monitor that hangs
    add_laptop; run on; trust; run off
    INKTOP_LIMIT_SECONDS=17 run on; laptop "$IP" "sleep 973" 2>/dev/null & soon grep -q "^state=on" "$RUN.state"; sleep 1; m="$(cat "$RUN/monitor.pid")"; kill -STOP "$m"
    ok "a monitor that hangs: the watcher closes after the end" '[ ! -e "$RUN/closing" ] && closed 45 && says "on for 2 hours" && all_undone && ! [ -d "/proc/$m" ] && ! pgrep -xf "sleep 973" > /dev/null'
    INKTOP_LIMIT_SECONDS=13 run on; m="$(cat "$RUN/monitor.pid")"; n=0; until [ -e "$RUN/closing" ] || [ $n -gt 1500 ]; do sleep 0.01; n=$((n + 1)); done; kill -STOP "$m"
    ok "one that hangs while turning off: the watcher finishes it" 'closed 65 && says "stuck while turning off" && all_undone && ! [ -d "/proc/$m" ]'
}

part_taps() {  # many at once
    # The start of connect.sh, up to what it does, gives the lock on its own. Each try notes when it got the lock and when it gave it back.
    sed '/^case "$1" in$/,$d' "$IK/connect.sh" > "$T/lock.sh"
    cat >> "$T/lock.sh" <<'TRY'
take_lock 30 || { echo "none $?" >> "$T/got"; exit; }
mkdir "$T/inside" 2>/dev/null || echo "two at once" >> "$T/got"
sleep 0.05; rmdir "$T/inside"; echo one >> "$T/got"
[ "$1" = die ] && kill -KILL $$
release_lock
TRY
    many() {  # many <rounds> <shell>
        : > "$T/got"; n=0; while [ $n -lt "$1" ]; do
            [ -L "$RUN.busy" ] || ln -s "99999999-$n" "$RUN.busy"; pids=""                    # left behind by one that died
            for i in 1 2 3 4 5 6 7 8; do [ $i = 3 ] && how=die || how=""; $2 "$T/lock.sh" $how 2>/dev/null & pids="$pids $!"; done
            wait $pids 2>/dev/null; n=$((n + 1))
        done
        [ "$(grep -c one "$T/got")" = $(($1 * 8)) ] && ! grep -v one "$T/got"
    }
    ok "a lock left behind, 8 at once, one of them dies: always one after the other" 'many 8 "$SH"'
    if command -v busybox > /dev/null; then ok "the same in BusyBox, the Kindle's shell" 'many 8 "busybox sh"'; else echo "     not tested here: the lock in BusyBox"; fi
    rm -f "$RUN".busy*
}

part_lock() {
    add_laptop
    ln -s "$$-1" "$RUN.busy"; run on; ok "a lock of an earlier program with the same number is left behind too" 'is on && [ "$(run status)" = on ]'
    run off; ln -s "99999999-1" "$RUN.busy"; ( run on & run on & wait ); ok "two taps on a left lock: one server" 'is on && [ "$(sshds)" = 1 ] && [ "$(grep -c . "$T/fw")" = 4 ]'; run off
    ok "and nothing is left" all_undone
    chmod 555 "$T/real"; since="$(date +%s)"; run on 2> "$T/err"; took=$(($(date +%s) - since)); chmod 755 "$T/real"
    ok "when nothing can be written there it gives up after $took s and says so" '[ $took -le 6 ] && grep -q "is it full" "$T/err" && all_undone'
    # A full /tmp: files can be made, but nothing can be written into them. The stand-ins themselves may still write (see stub).
    full() { ( trap "" XFSZ; ulimit -S -f 0; "$@" ); }
    since="$(date +%s)"; full timeout 40 $SH "$IK/connect.sh" on 2>&1 | cat > "$T/err"; took=$(($(date +%s) - since))
    ok "a full /tmp: it gives up after $took s, leaves nothing, and says why" '[ $took -le 10 ] && grep -q "is it full" "$T/err" && all_undone'
    ( trap "" XFSZ; run on ); ok "with space again it turns on" 'is on && [ "$(run status)" = on ]'
    for p in monitor watcher; do prlimit --fsize=0:unlimited --pid "$(cat "$RUN/$p.pid")"; done
    full timeout 60 $SH "$IK/connect.sh" off 2> /dev/null; ok "when it fills up while on, off still closes everything" all_undone
    ( trap "" XFSZ; INKTOP_LIMIT_SECONDS=11 run on ); for p in monitor watcher; do prlimit --fsize=0:unlimited --pid "$(cat "$RUN/$p.pid")"; done
    ok "and so does the time limit" 'wait_off 30 && all_undone'
}

part_files() {
    rm -rf "$IK"; D="$US"; export INKTOP_TOOLS_FROM="$T/tools" INKTOP_TOOLS_LIST="$T/tools.txt"
    mkdir "$T/tools"; for p in luajit dropbear; do echo $p > "$T/tools/$p"; done; ( cd "$T/tools" && sha256sum luajit dropbear ) > "$T/tools.txt"
    mv "$T/tools" "$T/away"; ok "without our programs nothing is copied" '! sh laptop/install-remote.sh "$D" > "$T/o" && grep -q "Build them with" "$T/o" && [ ! -e "$IK" ]'; mv "$T/away" "$T/tools"
    sh laptop/install-remote.sh "$D" > /dev/null; ok "install copies eleven files and our programs" '[ "$(find "$IK" "$D/documents" -type f ! -path "*/tools/*" | wc -l)" = 11 ] && [ "$(find "$IK/tools" -type f | wc -l)" = 3 ] && cmp -s "$INKTOP_TOOLS_FROM/dropbear" "$IK/tools/dropbear"'
    add_laptop
    echo n | sh laptop/uninstall-remote.sh "$D" > /dev/null; ok "uninstall stops unless Remote is off" '[ -f "$IK/connect.sh" ]'
    printf 'y\nn\n' | sh laptop/uninstall-remote.sh "$D" > /dev/null
    ok "uninstall can keep the keys" '[ -f "$IK/keys/authorized_keys" ] && [ "$(find "$IK" "$D/documents" -type f | wc -l)" = 1 ]'
    sh laptop/install-remote.sh "$D" > /dev/null; printf 'y\ny\n' | sh laptop/uninstall-remote.sh "$D" > /dev/null
    ok "or remove everything" '[ ! -e "$IK" ]'
    ok "a folder that is not a Kindle is refused" '! sh laptop/install-remote.sh "$HOME" > /dev/null'
}

part_page() {
    add_laptop
    export TEST_TRUST="mkdir -p $HOME/.ssh; ssh-keyscan -p $P -t ed25519 $IP 2>/dev/null | sed 's/^[^ ]* /inktop-kindle /' > $HOME/.ssh/inktop_known_hosts"
    DISPLAY="$SCREEN" INKTOP_ANSWER_SECONDS=30 python3 tests/test-remote-page.py --live || bad=1
}

"part_$1"
ok "nothing was painted on the screen" '[ ! -e "$T/painted" ]'
exit $bad
