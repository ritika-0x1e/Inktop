#!/bin/sh
# Runs Remote on a computer: real SSH logins, with stand-ins for the Kindle's own commands and system files.
# It checks the scripts' logic, not a real Kindle.
# First, once: tests/build-dropbear.sh /some/folder
# Usage: INKTOP_TEST_DROPBEAR=/some/folder tests/test-connect.sh [refuse|login|fail|watch|files]     no name runs all, side by side

cd "$(dirname "$0")/.." || exit 1
DB="$INKTOP_TEST_DROPBEAR"
[ -x "$DB/dropbear" ] && [ -x "$DB/dbclient" ] || { echo "Set INKTOP_TEST_DROPBEAR to a folder made by tests/build-dropbear.sh"; exit 1; }

PARTS="refuse login fail watch files"
if [ -z "$1" ]; then
    OUT="$(mktemp -d)"; bad=0; jobs=""
    for p in $PARTS; do sh "$0" "$p" > "$OUT/$p" 2>&1 & jobs="$jobs $p:$!"; done
    for j in $jobs; do wait "${j#*:}" || { bad=1; echo "part ${j%:*} failed" >> "$OUT/${j%:*}"; }; done
    for p in $PARTS; do echo "-- $p"; cat "$OUT/$p"; done
    rm -rf "$OUT"; exit $bad
fi

case "$1" in refuse) N=1 ;; login) N=2 ;; fail) N=3 ;; watch) N=4 ;; files) N=5 ;; *) echo "No part named $1"; exit 1 ;; esac
P=$((22020 + N)); IP="127.0.7.$N"; ME="$(id -un)"
SH="${TEST_SH:-dash}"                                  # not busybox: its built-in commands would bypass the stand-ins
T="$(mktemp -d)"; B="$T/bin"; US="$T/us"; IK="$US/inktop"
export T IP HOME="$T/home"
mkdir "$T/real"; ln -s real "$T/link"; RUN="$(cd "$T/real" && pwd -P)/inktop-remote"       # /tmp may be a link on the Kindle
mkdir -p "$B" "$HOME" "$IK/keys" "$US/documents" "$US/system" "$US/koreader/libs" "$T/root/etc" "$T/root/proc/device-tree" "$T/root/sys/class/udc/x"
run() { $SH "$IK/connect.sh" "$@"; }
trap 'touch "$RUN/stop" 2>/dev/null; sleep 2; run off > /dev/null 2>&1; rm -rf "$T"' EXIT

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$B/$1"; chmod +x "$B/$1"; }
stub eips 'case "$1" in -c) : > "$T/screen" ;; -i) echo "    xres:   $(cat "$T/xres")   yres:   1448" ;; *) shift 2; echo "$*" >> "$T/screen" ;; esac'
stub lipc-get-prop 'case "$2" in driveModeState) cat "$T/drive" ;; activeApp) cat "$T/app" ;; *) cat "$T/awake" ;; esac 2>/dev/null'
stub lipc-set-prop '[ "$2" = start ] && { echo "$3" >> "$T/opened"; exit; }; [ -e "$T/nosleep" ] || echo "$4" > "$T/awake"'
stub ifconfig 'a="$(cat "$T/addr")"; echo "wlan0  Link encap:Ethernet"; [ -n "$a" ] && echo "  inet addr:$a  Bcast:0.0.0.0  Mask:255.0.0.0"; exit 0'
# keeps the list of rules in a file; -D fails when the rule is not there, as the real one does
stub iptables 'o="$1"; shift; touch "$T/fw"
case "$o" in -I) [ -e "$T/nofw" ] && exit 1; echo "$*" >> "$T/fw" ;;
-D) [ -e "$T/stuckfw" ] && exit 1; grep -qxF -- "$*" "$T/fw" || exit 1; grep -vxF -- "$*" "$T/fw" > "$T/fw2"; mv "$T/fw2" "$T/fw" ;; esac'
cp "$DB/dropbear" "$DB/dbclient" "$US/koreader/"; : > "$US/koreader/libs/libz.so.1.txt"
Z="$(ldd "$DB/dropbear" | sed -n 's/.*libz.* => \([^ ]*\).*/\1/p')"; cp "${Z:-/dev/null}" "$US/koreader/libs/libz.so.1"
cp kindle/inktop/connect.sh "$IK/"
sed "s/^PORT=.*/PORT=$P/" kindle/inktop/device.conf > "$IK/device.conf"

printf 'amzn,imx6sll-rex\0fsl,imx6sll\0' > "$T/root/proc/device-tree/compatible"
echo "Kindle 5.15.1.1 (1234 567)" > "$T/root/etc/prettyversion.txt"
printf "fsp /mnt/us fuse.fsp rw 0 0\n/dev/loop/0 /mnt/base-us vfat rw 0 0\n" > "$T/root/proc/mounts"
echo "not attached" > "$T/root/sys/class/udc/x/state"
echo 1072 > "$T/xres"; echo "$IP" > "$T/addr"; echo 0 > "$T/awake"; : > "$T/fw"; echo 0 > "$T/drive"; echo com.lab126.KPPMainApp > "$T/app"
export PATH="$B:$PATH" INKTOP_TEST=1 INKTOP_HOME="$IK" INKTOP_KOREADER="$US/koreader" INKTOP_TMP="$T/link" INKTOP_ROOT="$T/root" \
    INKTOP_POLL_SECONDS=1 INKTOP_READ_SECONDS=2 INKTOP_CODE_SECONDS=2 INKTOP_PORT="$P" INKTOP_USER="$ME"

bad=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; sed 's/^/     screen: /' "$T/screen"; tail -n 8 "$RUN/log" "$IK/connect.log" 2>/dev/null; fi; }
screen() { grep -qF -- "$1" "$T/screen"; }
wait_off() { n=0; while [ "$(run status)" = on ] && [ $n -lt "${1:-15}" ]; do sleep 1; n=$((n + 1)); done; [ "$(run status)" = off ]; }
sshds() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -cF -- "-> $RUN/dropbear"; }
all_undone() { [ "$(run status)" = off ] && [ "$(sshds)" = 0 ] && [ ! -s "$T/fw" ] && [ "$(cat "$T/awake")" = "${1:-0}" ] && [ ! -e "$RUN" ] && [ ! -e "$RUN.lock" ]; }
add_laptop() { sh laptop/add-laptop.sh "$US" > /dev/null; }
trust() { mkdir -p "$HOME/.ssh"; ssh-keyscan -p "$P" -t ed25519 "$IP" 2>/dev/null | sed 's/^[^ ]* /inktop-kindle /' > "$HOME/.ssh/inktop_known_hosts"; }
laptop() { sh laptop/connect.sh "$@" < /dev/null; }

part_refuse() {
    run on; ok "without a laptop key it does not start" 'screen "No laptop" && all_undone'
    add_laptop
    echo 800 > "$T/xres"; run on; ok "another model with the same board is refused" 'screen "model has not been tested" && all_undone'; echo 1072 > "$T/xres"
    echo "Kindle 5.16.3 (1)" > "$T/root/etc/prettyversion.txt"
    run on; ok "another firmware is refused" 'screen "firmware has not been tested: 5.16.3" && all_undone'
    echo "Kindle 5.15.1.1 (1)" > "$T/root/etc/prettyversion.txt"
    : > "$T/addr"; run on; ok "without Wi-Fi it says so and stops" 'screen "not on Wi-Fi" && all_undone'; echo "$IP" > "$T/addr"
    echo configured > "$T/root/sys/class/udc/x/state"
    run on; ok "with the cable in a computer it does not start" 'screen "cable is connected" && all_undone'
    echo "not attached" > "$T/root/sys/class/udc/x/state"
    echo 1 > "$T/drive"; run on; ok "the same when only the drive service says so" 'screen "cable is connected" && all_undone'; echo 0 > "$T/drive"
    cp "$T/root/proc/mounts" "$T/m"; echo "fsp /mnt/us fuse.fsp rw 0 0" > "$T/root/proc/mounts"
    run on; ok "the same when only the storage is gone" 'screen "cable is connected" && all_undone'; cp "$T/m" "$T/root/proc/mounts"
    : > "$T/screen"; rm -f "$T/opened"; sleep 6; ok "the message comes back after the library has drawn over it" 'screen "cable is connected"'
    sleep 3; ok "then the home screen is opened again, once" '[ "$(cat "$T/opened")" = app://com.lab126.booklet.home ]'
    echo com.lab126.booklet.reader > "$T/app"; rm -f "$T/opened"; run on; sleep 9
    ok "but not when a book is open" '[ ! -e "$T/opened" ]'; echo com.lab126.KPPMainApp > "$T/app"; run off
    mv "$US/koreader/dropbear" "$T/away"; run on; ok "without KOReader it says so" 'screen "KOReader" && all_undone'
}

part_login() {
    ok "starts off" '[ "$(run status)" = off ]'
    add_laptop; run toggle
    ok "one tap turns it on" '[ "$(run status)" = on ]'
    ok "the screen shows the laptop command" 'screen "./connect.sh $IP"'
    ok "it listens on the Wi-Fi address only" '[ "$(netstat -ltn | grep -c ":$P ")" = 1 ] && netstat -ltn | grep -qF "$IP:$P "'
    ok "the firewall opens two rules, for wlan0 and this address and port" '[ "$(grep -c . "$T/fw")" = 2 ] && [ "$(grep -c "wlan0 -[ds] $IP -p tcp --[ds]port $P " "$T/fw")" = 2 ]'
    ok "it is kept awake" '[ "$(cat "$T/awake")" = 1 ]'
    code="$(ssh-keyscan -p "$P" -t ed25519 "$IP" 2>/dev/null | ssh-keygen -lf - | cut -d" " -f2)"
    ok "the code on the screen is the one ssh shows" '[ -n "$code" ] && screen "$code"'
    laptop "$IP" true 2> "$T/err"; ok "an unknown Kindle is not trusted silently" '[ $? -ne 0 ] || ! grep -q "Host key verification failed" "$T/err"; grep -q "verification failed" "$T/err"'
    trust
    ok "a laptop with a key gets in" '[ "$(laptop "$IP" echo hello 2>/dev/null)" = hello ]'
    ok "without an address the last one is used" '[ "$(laptop echo again 2>/dev/null)" = again ]'
    ok "spaces in a command arrive" '[ "$(laptop "echo a  b | wc -c" 2>/dev/null)" = 4 ]'
    echo picture > "$T/pic"; C="$HOME/.ssh/inktop_config"
    ok "scp works" 'scp -q -F "$C" "$T/pic" "inktop:$T/pic-scp" && cmp -s "$T/pic" "$T/pic-scp"'
    ok "old-style scp works" 'scp -O -q -F "$C" "$T/pic" "inktop:$T/pic-old" && cmp -s "$T/pic" "$T/pic-old"'
    ok "sftp works" 'echo "put $T/pic $T/pic-sftp" | sftp -q -b - -F "$C" inktop > /dev/null && cmp -s "$T/pic" "$T/pic-sftp"'
    ssh-keygen -q -t ed25519 -N "" -f "$T/other"
    INKTOP_KEY="$T/other" laptop "$IP" true 2> "$T/err"; ok "a laptop whose key was not added is refused" '[ $? -ne 0 ] || false; grep -q "Permission denied" "$T/err"'
    ok "passwords are not offered" 'ssh -v -F "$C" -o PubkeyAuthentication=no -o PasswordAuthentication=yes -o BatchMode=yes inktop true 2>&1 < /dev/null | grep "can continue" | grep -v password | grep -q publickey'
    laptop "$IP" true 2>/dev/null
    laptop "sleep 987$N" 2>/dev/null & sleep 2
    ok "a session is open" '[ "$(sshds)" = 2 ] && pgrep -f "sleep 987$N" > /dev/null'
    run toggle
    ok "one tap turns it off, sessions and their programs too" 'all_undone && ! pgrep -xf "sleep 987$N" > /dev/null'
    ok "the screen says off" 'screen "Remote is off."'
    ok "the log is kept" 'grep -q "turning off" "$IK/connect.log"'
    cp "$IK/keys/dropbear_ed25519_host_key" "$T/key1"; echo 1 > "$T/awake"; run on
    ok "the Kindle keeps its key" 'cmp -s "$T/key1" "$IK/keys/dropbear_ed25519_host_key" && [ "$(laptop "$IP" echo hi 2>/dev/null)" = hi ]'
    ( run toggle & run toggle & wait ); wait_off
    ok "two quick taps end off, with the earlier sleep setting back" 'all_undone 1'
    echo 0 > "$T/awake"; rm "$IK/keys/dropbear_ed25519_host_key"; run on
    ok "another device at that address is refused" '! laptop "$IP" true 2> "$T/err" && grep -q "IDENTIFICATION HAS CHANGED\|verification failed" "$T/err"'
}

part_fail() {
    add_laptop
    touch "$T/nosleep"; run on; ok "it stops when it cannot stay awake" 'screen "kept awake" && all_undone'; rm "$T/nosleep"
    : > "$T/awake"; run on; ok "it stops when the sleep setting cannot be read" 'screen "kept awake" && [ "$(run status)" = off ] && [ "$(sshds)" = 0 ]'; echo 0 > "$T/awake"
    touch "$T/nofw"; run on; ok "it stops when the firewall does not open" 'screen "firewall could not" && all_undone'; rm "$T/nofw"
    echo 192.0.2.77 > "$T/addr"; run on; ok "it stops when SSH cannot use the address" 'screen "SSH server did not start" && all_undone'; echo "$IP" > "$T/addr"
    echo broken > "$T/k"; cp "$IK/keys/dropbear_ed25519_host_key" "$T/good"; cp "$T/k" "$IK/keys/dropbear_ed25519_host_key"
    run on; ok "a damaged Kindle key is noticed" 'screen "fingerprint could not" && all_undone'; cp "$T/good" "$IK/keys/dropbear_ed25519_host_key"
    run on; touch "$T/stuckfw"; run off
    ok "it admits what it could not undo" 'screen "could not be undone: firewall" && screen "Restart the Kindle"'
    rm "$T/stuckfw"; run off; ok "a later tap finishes the job" 'all_undone'
    run on; kill -KILL "$(cat "$RUN/monitor.pid")"
    run toggle; ok "after a crash, a tap turns the rest off" 'screen "stopped by itself" && all_undone'
}

part_watch() {
    add_laptop; run on; trust
    echo 127.0.7.99 > "$T/addr"; ok "a new address turns it off" 'wait_off && screen "address changed" && all_undone'; echo "$IP" > "$T/addr"
    run on; : > "$T/addr"; ok "losing Wi-Fi turns it off" 'wait_off && screen "Wi-Fi was lost" && all_undone'; echo "$IP" > "$T/addr"
    run on; laptop "$IP" "sleep 60" 2>/dev/null & sleep 6; before="$(cksum "$IK/connect.log")"
    echo configured > "$T/root/sys/class/udc/x/state"
    ok "the cable in a computer turns it off" 'wait_off && screen "cable was connected" && all_undone'
    ok "and nothing is written to the drive then" '[ "$before" = "$(cksum "$IK/connect.log")" ]'
    echo "not attached" > "$T/root/sys/class/udc/x/state"
    INKTOP_IDLE_SECONDS=5 run on; laptop "$IP" "sleep 9" 2>/dev/null & sleep 8
    ok "it stays on while somebody is connected" '[ "$(run status)" = on ]'
    sleep 4; ok "the count starts when the last session ends" '[ "$(run status)" = on ]'
    ok "then it turns itself off" 'wait_off 10 && screen "Nobody was connected" && all_undone'
}

part_files() {
    rm -rf "$IK"; D="$US"
    sh laptop/install-remote.sh "$D" > /dev/null; ok "install copies three files" '[ "$(find "$IK" "$D/documents" -type f | wc -l)" = 3 ]'
    add_laptop; printf 'ssh-ed25519 AAAA other' > "$IK/keys/authorized_keys"; add_laptop; add_laptop
    ok "adding a laptop twice adds it once, on its own line" '[ "$(grep -c "^ssh-ed25519 " "$IK/keys/authorized_keys")" = 2 ]'
    echo n | sh laptop/uninstall-remote.sh "$D" > /dev/null; ok "uninstall stops unless Remote is off" '[ -f "$IK/connect.sh" ]'
    printf 'y\nn\n' | sh laptop/uninstall-remote.sh "$D" > /dev/null
    ok "uninstall can keep the keys" '[ -f "$IK/keys/authorized_keys" ] && [ ! -e "$IK/connect.sh" ] && [ ! -e "$D/documents/Connect.sh" ]'
    sh laptop/install-remote.sh "$D" > /dev/null; printf 'y\ny\n' | sh laptop/uninstall-remote.sh "$D" > /dev/null
    ok "or remove everything" '[ ! -e "$IK" ]'
    ok "a folder that is not a Kindle is refused" '! sh laptop/install-remote.sh "$HOME" > /dev/null'
}

"part_$1"
exit $bad
