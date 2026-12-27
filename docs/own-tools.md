# Version 4, part 1: our own tools
Decided by the owner on 2026-12-27: Inktop must run on a Kindle without KOReader. KOReader stays a reader that can be chosen. This page is the brief for the builder.

**Work in** the folder and on the branch named in [plan.md](plan.md#three-tracks), log in `docs/build-log-v4.md`. Laptop only: nothing goes to the Kindle.

## Done when
- No path into `koreader/` is left in `kindle/` and `laptop/`, except where KOReader is a reader, its reading history for the dashboard, and the one fallback for Remote below.
- All tests pass with no `koreader/` folder in the pretended Kindle, and again with one.
- One script builds the programs again from the sources, with fixed versions and checksums.

## Which programs
| Today, from KOReader | Ours | Licence, to check in the source |
| --- | --- | --- |
| `luajit`, runs every page | LuaJIT, commit `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`, the one KOReader uses | MIT, with the notices of Lua and dlmalloc |
| `dropbear`, Remote's server | Dropbear 2026.95, without KOReader's changes | A bundle of permissive licences; keep the whole file |
| `dbclient`, only to make the Kindle's key at the first start | `dropbearkey` from the same source, which makes the key directly | the same |
| `libs/libz.so.1` | zlib 1.4, built into dropbear, so there is no separate file | zlib |

KOReader's own copies are not used: its Dropbear and LuaJIT carry changes from a project under the AGPL.

## How to build
What the present programs need, read from the files: 32-bit ARM, version 7, soft-float calling (`gnueabi`), system library no newer than what the Kindle has. They ask for GLIBC_2.4.

- **For the Kindle:** koxtoolchain, target `kindlepw2`. It is the family of compilers KOReader's own programs are made with, so it is known to fit this Kindle. Unpacked into a folder,
  no installing and no `sudo`.
- **LuaJIT needs a second compiler** for the small 32-bit helper programs that run on the laptop during the build. `gcc -m32` does not link on the owner's laptop, and the missing package
  would need `sudo`. Use Zig for that part alone (`zig cc -target x86-linux-musl`). This has not been tried.
- `laptop/build-tools.sh <empty folder>` downloads, checks every checksum before use, builds, and prints the checksums of the results. Downloads and results stay outside the
  repository; add a line to `.gitignore` for the folder of results, `/tools/`.
- LuaJIT is built without KOReader's changes. Look for code of ours that relies on them (`table.pack`, `ffi.C` names that need a library).
- Check each result with `readelf`: ARM, soft-float, `GLIBC_` versions not above 2.4 if possible, and only libraries that are on the Kindle. If a higher one is needed, write it down
  and stop there.
- **If this cannot be finished, stop and report.** Do not use KOReader's files or another source instead.

### Downloads, and nothing else
| What | Address | SHA-256 |
| --- | --- | --- |
| Compiler, 100 MB | `https://github.com/koreader/koxtoolchain/releases/download/2026.08/kindlepw2.tar.zst` | `84bc8b4143796ba0c9e6306aefc596ca2e2685cf9174a285bb14f36425de8104` |
| Zig 0.17.1, 57 MB | `https://ziglang.org/download/0.17.1/zig-x86_64-linux-0.17.1.tar.xz` | `3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a` |
| Dropbear 2026.95 | `https://matt.ucc.asn.au/dropbear/releases/dropbear-2026.95.tar.bz2` | `931b8ed5e8f5493951af656bf0e52164e7cc49a073f8942fabb580472680ad36` |
| zlib 1.4 | `https://zlib.net/zlib-1.4.tar.xz` | `4f11c512053d7bab8d9e9b89bde3575add3e4c50a383b42ef6cb837035fc5a7c` |
| LuaJIT | `https://github.com/LuaJIT/LuaJIT`, by git, at the commit above | the commit is the check |

The checksums were read from the projects' pages, GitHub and Zig's index, not from downloaded files. A difference means stop. The compiler's project names no licence; it is
only used for building and not passed on.

## In Inktop
- The programs live in `/mnt/us/inktop/tools/`, with a `licences/` folder beside them and a list with version, source address and checksum. One place in the code knows this folder.
- As today, pages and Remote run from a copy in `/tmp`.
- The programs are not in git. The install script takes them from the folder of results, compares the checksums, and stops with a clear message when they are missing. For the public
  release they are attached to the GitHub release.
- `docs/credits.md` belongs to the planning chat: list what has to be added, under "For the docs".
- Installing or updating removes nothing of KOReader. Uninstalling removes `tools/`.

## Remote, the careful part
KOReader's Dropbear was changed in where it looks for keys, in not leaving its folder, and in how it treats a missing password. The original has the start option `-D` for the folder of
allowed laptops, and `-r` for the Kindle's key.
- Kept as they are: the Kindle's key, so laptops see the same Kindle, the allowed laptops, "allow once", the time limit, both background parts, and every closing rule.
- Password login stays impossible: the start options must say so, and a test must try it.
- The original also checks the owner and rights of the key files, and the login shell of the user. On the Kindle's drive every file is open to all, so the copy in `/tmp` must have
  strict rights.
- **Fallback, for one version:** when our server does not start, or does not answer inside the Kindle, and KOReader's is there, Remote uses KOReader's and says so on its page and in the log.
  This is the only place that still knows `koreader/dropbear`. It goes away after ours has worked on the Kindle.
- The cable stays the way back: nothing in `/mnt/us/documents` or in the USB drive's work is changed.
- Tests: `tests/build-dropbear.sh` builds the original 2026.95 for the laptop, without the changes, and `test-connect.sh` runs with it: real logins, a wrong key, a password, a new laptop
  asking, once, always, the 2 hours, a start with an old key, and the fallback.

## Readers
- `reader=` can be `amazon`, `verso` or `koreader`. New installs get `amazon`. An existing setting is never changed.
- System, Reader shows those that are there; Amazon's is always there.
- If the chosen reader is gone, Read opens Amazon's and a note says why.
- **To settle first:** what "Read" does for Amazon's reader. Its books are opened from Amazon's library, and Inktop comes back as soon as Amazon's home has opened. The simplest is to
  behave like the tile Kindle: open it and stay away until Inktop is tapped. Build that, and note it as not tested.

## What only the Kindle can show
That the programs start at all, the pages' speed and memory, a login from the laptop with the old key, sleep and the time limit. After the build is checked, the owner decides about a
trial. The first one runs from `/tmp`, beside the installed version. A test with KOReader's folder renamed, and removing that folder, are later and only the owner's choice.

## Not in it
The public release itself, choosing parts, the update icon, KPM, a licence for Inktop, the small faults in [fixes.md](fixes.md), and anything in `apps/daily/`.
