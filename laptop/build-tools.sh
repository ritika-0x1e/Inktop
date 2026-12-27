#!/bin/sh
# Builds Inktop's own programs for the Kindle from the original projects: LuaJIT, and Dropbear with zlib inside.
# Usage: laptop/build-tools.sh /an/empty/folder
# It works in that folder, needs about 1.5 GB there, and installs nothing. The programs go to tools/kindle/, which git ignores.
# To use files that were downloaded before: INKTOP_DOWNLOADS=/folder. Their checksums are compared all the same.
# Needs: Linux on x86-64, curl, git, make, tar, xz, zstd, bzip2, sha256sum. No compiler of the laptop is used.
set -e
REPO="$(cd "$(dirname "$0")/.." && pwd)"
[ -n "$1" ] || { echo "Usage: $0 /an/empty/folder"; exit 1; }
mkdir -p "$1"; W="$(cd "$1" && pwd)"
[ -z "$(ls -A "$W")" ] || { echo "$W is not empty."; exit 1; }
case "$W" in *[!A-Za-z0-9/._-]*) echo "The folder's path may only have letters, digits and . _ - in it."; exit 1 ;; esac
stop() { echo "STOPPED: $1"; exit 1; }
for c in curl git make tar xz zstd bzip2 sha256sum; do command -v $c > /dev/null || stop "$c is missing."; done
D="${INKTOP_DOWNLOADS:-$W/downloads}"; mkdir -p "$D"; D="$(cd "$D" && pwd)"
OUT="${INKTOP_TOOLS_OUT:-$REPO/tools/kindle}"; LIST="$REPO/laptop/tools.txt"
LUAJIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180

get() {  # get <file> <address> <checksum>
    [ -f "$D/$1" ] || { echo "Downloading $1"; curl -fsSL -o "$D/$1.part" "$2" && mv "$D/$1.part" "$D/$1" || stop "$2 could not be downloaded."; }
    [ "$(sha256sum < "$D/$1" | cut -d' ' -f1)" = "$3" ] || stop "$1 is not the expected file: its checksum differs. Nothing of it was used."
}
get kindlepw2.tar.zst https://github.com/koreader/koxtoolchain/releases/download/2026.08/kindlepw2.tar.zst 84bc8b4143796ba0c9e6306aefc596ca2e2685cf9174a285bb14f36425de8104
get zig.tar.xz https://ziglang.org/download/0.17.1/zig-x86_64-linux-0.17.1.tar.xz 3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
get dropbear.tar.bz2 https://matt.ucc.asn.au/dropbear/releases/dropbear-2026.95.tar.bz2 931b8ed5e8f5493951af656bf0e52164e7cc49a073f8942fabb580472680ad36
get zlib.tar.xz https://zlib.net/zlib-1.4.tar.xz 4f11c512053d7bab8d9e9b89bde3575add3e4c50a383b42ef6cb837035fc5a7c
[ -d "$D/luajit" ] || { echo "Downloading luajit"; git clone -q https://github.com/LuaJIT/LuaJIT "$D/luajit" || stop "LuaJIT could not be downloaded."; }

echo "Unpacking"
cd "$W"
mkdir compiler zig zlib dropbear build
tar --zstd -xf "$D/kindlepw2.tar.zst" -C compiler
chmod -R u+w compiler                             # it comes read-only, and then the folder could not be deleted
tar -xJf "$D/zig.tar.xz" -C zig --strip-components=1
tar -xJf "$D/zlib.tar.xz" -C zlib --strip-components=1
tar -xjf "$D/dropbear.tar.bz2" -C dropbear --strip-components=1
git clone -q --no-checkout "$D/luajit" luajit
git -C luajit checkout -q --detach "$LUAJIT" && [ "$(git -C luajit rev-parse HEAD)" = "$LUAJIT" ] || stop "LuaJIT's commit $LUAJIT was not found."
HOST=arm-kindlepw2-linux-gnueabi
C="$W/compiler/x-tools/$HOST/bin/$HOST-"
[ -x "${C}gcc" ] || stop "The compiler is not where it was expected."

# LuaJIT builds small helper programs that run here and must be 32-bit, like the Kindle. Only for them: Zig.
printf '#!/bin/sh\nexec "%s" cc -target x86-linux-musl "$@"\n' "$W/zig/zig" > helper-cc; chmod +x helper-cc
export ZIG_GLOBAL_CACHE_DIR="$W/zig-cache" ZIG_LOCAL_CACHE_DIR="$W/zig-cache"
jobs="$(nproc 2>/dev/null || echo 2)"; [ "$jobs" -le 6 ] || jobs=6
tried() { "$@" >> "$log" 2>&1 || { tail -n 25 "$log"; stop "$log has the rest."; }; }

echo "Building LuaJIT"
log="$W/luajit.log"
# _GNU_SOURCE: otherwise it asks for a function of GLIBC 2.7. -static-libgcc: one library less that has to be on the Kindle.
tried make -C luajit -j"$jobs" HOST_CC="$W/helper-cc" CROSS="$C" TARGET_SYS=Linux BUILDMODE=static TARGET_CFLAGS=-D_GNU_SOURCE= TARGET_LDFLAGS=-static-libgcc

echo "Building zlib and Dropbear"
log="$W/zlib.log"
( cd zlib; CHOST=$HOST CC="${C}gcc" AR="${C}ar" RANLIB="${C}ranlib"; export CHOST CC AR RANLIB; tried ./configure --static; tried make -j"$jobs" libz.a ) || exit 1
log="$W/dropbear.log"
cp "$REPO/laptop/dropbear-options.h" build/localoptions.h
( cd build
  CC="${C}gcc" AR="${C}ar" RANLIB="${C}ranlib" STRIP="${C}strip" CPPFLAGS="-I../zlib" LDFLAGS="-L../zlib -Wl,--as-needed"
  export CC AR RANLIB STRIP CPPFLAGS LDFLAGS
  tried ../dropbear/configure --host=$HOST --disable-lastlog
  # One file of scp without the compiler's extra checks (_FORTIFY_SOURCE): they would ask for a function of GLIBC 2.8.
  ( CPPFLAGS="$CPPFLAGS -U_FORTIFY_SOURCE"; tried make obj/scpmisc.o ) || exit 1
  tried make -j"$jobs" PROGRAMS="dropbear dropbearkey scp" ) || exit 1

echo "Checking"
mkdir -p results/licences
cp luajit/src/luajit build/dropbear build/dropbearkey build/scp results/
"${C}strip" results/dropbear results/dropbearkey results/scp results/luajit
cp luajit/COPYRIGHT results/licences/LuaJIT.txt
cp dropbear/LICENSE results/licences/Dropbear.txt
cp dropbear/libtomcrypt/LICENSE results/licences/libtomcrypt.txt
cp dropbear/libtommath/LICENSE results/licences/libtommath.txt
cp zlib/LICENSE results/licences/zlib.txt
for p in luajit dropbear dropbearkey scp; do
    f="results/$p"
    "${C}readelf" -h "$f" > "$W/header"
    grep -q "Machine: *ARM" "$W/header" && grep -q "soft-float ABI" "$W/header" || stop "$p is not a soft-float ARM program."
    "${C}readelf" -d "$f" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' > "$W/libraries"
    while read -r l; do
        case "$l" in libc.so.6 | libm.so.6 | libdl.so.2 | libutil.so.1 | ld-linux.so.3) ;; *) stop "$p needs $l, which may not be on the Kindle." ;; esac
    done < "$W/libraries"
    needs="$("${C}readelf" -V "$f" | grep -o 'GLIBC_[0-9.]*' | sort -u | tr '\n' ' ')"
    [ "$needs" = "GLIBC_2.4 " ] || stop "$p asks for $needs. The Kindle's programs ask for GLIBC_2.4."
    echo "  $p: ARM, soft-float, $needs, $(tr '\n' ' ' < "$W/libraries")"
done

rm -rf "${OUT:?}.new"; mkdir -p "$(dirname "$OUT")"; cp -r results "$OUT.new"; rm -rf "${OUT:?}"; mv "$OUT.new" "$OUT"
echo; echo "Built. The programs are in $OUT:"
( cd "$OUT" && find . -type f | sed 's#^\./##' | sort | xargs sha256sum )
echo
if ( cd "$OUT" && grep -v '^#' "$LIST" | sed 's/^\([0-9a-f]*  [^ ]*\).*/\1/' | sha256sum -c --quiet - ); then echo "They are the same as in laptop/tools.txt."
else echo "They differ from laptop/tools.txt, so the install scripts will refuse them."; exit 1; fi
