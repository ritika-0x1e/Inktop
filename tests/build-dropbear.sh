#!/bin/sh
# Builds KOReader's version of the dropbear SSH server for this computer, so test-connect.sh can use real logins.
# Downloads the source and KOReader's patches; nothing from them is kept in this repository.
# Usage: tests/build-dropbear.sh /an/empty/folder      Needs: curl, gcc, make, patch, zlib headers
set -e
[ -n "$1" ] || { echo "Usage: $0 /an/empty/folder"; exit 1; }
mkdir -p "$1"; cd "$1"; OUT="$PWD"
[ -z "$(ls -A)" ] || { echo "$OUT is not empty."; exit 1; }
VERSION=2026.95
MD5=b63327b2001658e8c2ef0f100e169455            # the value KOReader pins
PATCHES=https://raw.githubusercontent.com/koreader/koreader-base/master/thirdparty/dropbear
curl -sfL -m 90 -o src.tgz "https://github.com/mkj/dropbear/archive/refs/tags/DROPBEAR_$VERSION.tar.gz"
echo "$MD5  src.tgz" | md5sum -c - > /dev/null
tar xzf src.tgz; cd "dropbear-DROPBEAR_$VERSION"
for p in dbscp-path nochdir-hack nopasswd-hack pubkey-hack; do
    curl -sf -m 30 "$PATCHES/$p.patch" | patch -s -p1
done
cat > localoptions.h <<O
#define INETD_MODE 0
#define DBSCP_PATH "$OUT"
#define SFTPSERVER_PATH "$OUT/sftp-server"
#define RSA_PRIV_FILENAME "settings/SSH/dropbear_rsa_host_key"
#define ECDSA_PRIV_FILENAME "settings/SSH/dropbear_ecdsa_host_key"
#define ED25519_PRIV_FILENAME "settings/SSH/dropbear_ed25519_host_key"
O
{ ./configure --disable-lastlog && make -j4 PROGRAMS="dropbear dbclient scp"; } > "$OUT/build.log" 2>&1 ||
    { tail -n 20 "$OUT/build.log"; exit 1; }
cp dropbear dbclient scp "$OUT/"
for s in /usr/lib/openssh/sftp-server /usr/libexec/openssh/sftp-server; do
    [ -x "$s" ] && ln -sf "$s" "$OUT/sftp-server"
done
echo "Built in $OUT"
