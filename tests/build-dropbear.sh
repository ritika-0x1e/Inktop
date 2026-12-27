#!/bin/sh
# Builds the original Dropbear for this computer, with the same choices as for the Kindle, so test-connect.sh can use real logins.
# Usage: tests/build-dropbear.sh /an/empty/folder      The programs go to tools/laptop/, which git ignores.
# Needs: curl, gcc, make, bzip2, zlib headers. INKTOP_DOWNLOADS=/folder uses a file that build-tools.sh has downloaded.
set -e
REPO="$(cd "$(dirname "$0")/.." && pwd)"
[ -n "$1" ] || { echo "Usage: $0 /an/empty/folder"; exit 1; }
mkdir -p "$1"; cd "$1"; W="$PWD"
[ -z "$(ls -A)" ] || { echo "$W is not empty."; exit 1; }
FILE="${INKTOP_DOWNLOADS:-$W}/dropbear.tar.bz2"
[ -f "$FILE" ] || curl -fsSL -m 90 -o "$FILE" https://matt.ucc.asn.au/dropbear/releases/dropbear-2026.95.tar.bz2
echo "931b8ed5e8f5493951af656bf0e52164e7cc49a073f8942fabb580472680ad36  $FILE" | sha256sum -c - > /dev/null
mkdir source build; tar -xjf "$FILE" -C source --strip-components=1
cp "$REPO/laptop/dropbear-options.h" build/localoptions.h
cd build
{ ../source/configure --disable-lastlog && make -j4 PROGRAMS="dropbear dropbearkey scp"; } > "$W/build.log" 2>&1 || { tail -n 20 "$W/build.log"; exit 1; }
mkdir -p "$REPO/tools/laptop"
cp dropbear dropbearkey scp "$REPO/tools/laptop/"
echo "Built in $REPO/tools/laptop"
