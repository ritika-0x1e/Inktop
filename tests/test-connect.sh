#!/bin/sh
# Runs Remote on a computer: real SSH logins, with stand-ins for the Kindle's own commands and system files.
# It checks the scripts' logic, not a real Kindle.
# First, once: tests/build-dropbear.sh /some/folder
# Usage: INKTOP_TEST_DROPBEAR=/some/folder INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-connect.sh [part]
# Parts: refuse login ask cable fail watch files page. No name runs all, side by side. page opens Remote's page in a nested screen.

cd "$(dirname "$0")/.." || exit 1
DB="$INKTOP_TEST_DROPBEAR"
[ -x "$DB/dropbear" ] && [ -x "$DB/dbclient" ] || { echo "Set INKTOP_TEST_DROPBEAR to a folder made by tests/build-dropbear.sh"; exit 1; }

PARTS="refuse login ask cable fail watch files page"
[ -x "$INKTOP_TEST_LUAJIT" ] || { echo "Set INKTOP_TEST_LUAJIT to a luajit program"; exit 1; }
if [ -z "$1" ]; then
    OUT="$(mktemp -d)"; bad=0; jobs=""
    for p in $PARTS; do sh "$0" "$p" > "$OUT/$p" 2>&1 & jobs="$jobs $p:$!"; done
    for j in $jobs; do wait "${j#*:}" || { bad=1; echo "part ${j%:*} failed" >> "$OUT/${j%:*}"; }; done
    for p in $PARTS; do echo "-- $p"; cat "$OUT/$p"; done
    rm -rf "$OUT"; exit $bad
fi

case "$1" in refuse) N=1 ;; login) N=2 ;; fail) N=3 ;; watch) N=4 ;; files) N=5 ;; page) N=6 ;; ask) N=7 ;; cable) N=8 ;; *) echo "No part named $1"; exit 1 ;; esac
P=$((22020 + N)); AP=$((22040 + N)); IP="127.0.7.$N"; CABLE="127.0.8.$N"; ME="$(id -un)"
SH="${TEST_SH:-dash}"                                  # not busybox: its built-in commands would bypass the stand-ins
T="$(mktemp -d)"; B="$T/bin"; US="$T/us"; IK="$US/inktop"
export T IP HOME="$T/home"
mkdir "$T/real"; ln -s real "$T/link"; RUN="$(cd "$T/real" && pwd -P)/inktop-remote"       # /tmp may be a link on the Kindle
mkdir -p "$B" "$HOME" "$IK/keys" "$US/documents" "$US/system" "$US/koreader/libs" "$T/root/etc" "$T/root/proc/device-tree" "$T/root/sys/class/udc/x"
run() { $SH "$IK/connect.sh" "$@"; }
trap 'touch "$RUN/stop" 2>/dev/null; sleep 2; run off > /dev/null 2>&1; rm -rf "$T"' EXIT

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$B/$1"; chmod +x "$B/$1"; }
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
stub iwgetid 'echo "Test network"'
stub iptables 'o="$1"; shift; touch "$T/fw"
case "$o" in -I) [ -e "$T/nofw" ] && exit 1; echo "$*" >> "$T/fw" ;;
-D) [ -e "$T/stuckfw" ] && exit 1; grep -qxF -- "$*" "$T/fw" || exit 1; grep -vxF -- "$*" "$T/fw" > "$T/fw2"; mv "$T/fw2" "$T/fw" ;; esac'
cp "$DB/dropbear" "$DB/dbclient" "$US/koreader/"; : > "$US/koreader/libs/libz.so.1.txt"
Z="$(ldd "$DB/dropbear" | sed -n 's/.*libz.* => \([^ ]*\).*/\1/p')"; cp "${Z:-/dev/null}" "$US/koreader/libs/libz.so.1"
cp kindle/inktop/connect.sh "$IK/"; cp -r kindle/inktop/ui "$IK/"; cp "$INKTOP_TEST_LUAJIT" "$US/koreader/luajit"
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
says() { grep -qF -- "$1" "$RUN.state"; }                # what the page would show
is() { grep -qx "state=$1" "$RUN.state"; }
wait_off() { n=0; while [ "$(run status)" = on ] && [ $n -lt "${1:-15}" ]; do sleep 1; n=$((n + 1)); done; [ "$(run status)" = off ]; }
sshds() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -cF -- "-> $RUN/dropbear"; }
askers() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -cF -- "-> $RUN/ui/luajit"; }
all_undone() { [ "$(run status)" = off ] && [ "$(sshds)" = 0 ] && [ "$(askers)" = 0 ] && [ "$(cat "$T/usbnet")" = 0 ] && [ ! -e "$T/root/sys/class/net/usb0" ] && [ ! -s "$T/fw" ] && [ "$(cat "$T/awake")" = "${1:-0}" ] && [ ! -e "$RUN" ] && [ ! -e "$RUN.lock" ]; }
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
    mv "$US/koreader/dropbear" "$T/away"; run on; ok "without KOReader it says so" 'says "KOReader" && all_undone'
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
    ok "scp works" 'scp -q -F "$C" "$T/pic" "inktop:$T/pic-scp" && cmp -s "$T/pic" "$T/pic-scp"'
    ok "old-style scp works" 'scp -O -q -F "$C" "$T/pic" "inktop:$T/pic-old" && cmp -s "$T/pic" "$T/pic-old"'
    ok "sftp works" 'echo "put $T/pic $T/pic-sftp" | sftp -q -b - -F "$C" inktop > /dev/null && cmp -s "$T/pic" "$T/pic-sftp"'
    ssh-keygen -q -t ed25519 -N "" -f "$T/other"
    ok "a laptop that was not allowed is refused by SSH" '! ssh -i "$T/other" -o BatchMode=yes -p "$P" -o UserKnownHostsFile="$HOME/.ssh/inktop_known_hosts" -o HostKeyAlias=inktop-kindle -F /dev/null -o IdentitiesOnly=yes "$ME@$IP" true 2> "$T/err" && grep -q "Permission denied" "$T/err"'
    ok "passwords are not offered" 'ssh -v -F "$C" -o PubkeyAuthentication=no -o PasswordAuthentication=yes -o BatchMode=yes inktop true 2>&1 < /dev/null | grep "can continue" | grep -v password | grep -q publickey'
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
    ok "scp works for it" 'echo x > "$T/x" && scp -q -F "$A/.ssh/inktop_config" "$T/x" "inktop:$T/x2" && cmp -s "$T/x" "$T/x2"'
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
    allow_once; ok "files can be copied with allow once" 'scp -q -o IdentitiesOnly=yes -i "$K" -F /dev/null -o BatchMode=yes -o HostKeyAlias=inktop-kindle -o UserKnownHostsFile="$Z/.ssh/inktop_known_hosts" -P "$P" "$T/x" "$ME@$IP:$T/x3" 2>/dev/null && cmp -s "$T/x" "$T/x3"'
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

part_files() {
    rm -rf "$IK"; D="$US"
    sh laptop/install-remote.sh "$D" > /dev/null; ok "install copies nine files" '[ "$(find "$IK" "$D/documents" -type f | wc -l)" = 9 ]'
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
