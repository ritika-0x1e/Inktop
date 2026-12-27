# Build log, version 4

Written by Claude Code, on the branch `version-4`. Newest first. Say what was tested on the Kindle and what was not.

## For the docs
Corrections for the planning chat to make in the other docs. Remove a line once it is done.

- **credits.md**, programs that Inktop passes on, built from the original sources without changes to them. Their licence texts are in `inktop/tools/licences/` on the Kindle:
  - LuaJIT, commit `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`, by Mike Pall, MIT. It contains code of Lua 5.1/5.2 (MIT) and dlmalloc (public domain).
  - Dropbear 2026.95, by Matt Johnston and others, a bundle of permissive licences, with its `scp` from OpenSSH. It contains LibTomCrypt and LibTomMath, with licence files of their own.
  - zlib 1.4, by Jean-loup Gailly and Mark Adler, zlib licence, inside `dropbear`.
  - Used for building only and not passed on: koxtoolchain 2026.08 and Zig 0.17.1.
- **connect.md, "What works"**: `sftp`, and `scp` without `-O`, need a program named `sftp-server`. Dropbear has none, and it is not among the five downloads. See "Decided by the owner" below.
  The command is now `scp -O -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/`.
- **README.md**: KOReader is no longer needed. Before installing, `laptop/build-tools.sh` has to be run, until there is a release with the programs.
- **device.md, decisions.md, plan.md**: "Inktop and Remote use KOReader's `luajit`, `dropbear` and `libz.so.1`" is no longer true on this branch.
- **own-tools.md**: a fourth program, `scp`, from the same Dropbear source. KOReader's server started KOReader's `scp`; without ours no file could be copied.
- **plan.md, tests**: the tests need `tools/laptop/`, made by `tests/build-dropbear.sh`. `INKTOP_TEST_DROPBEAR` is now only for the fallback.

## Decided by the owner, 2026-12-27
- **Copying files stays at `scp -O`.** Plain `scp` (without `-O`) and `sftp` do not work with our server: they need a program named `sftp-server`, which Dropbear does not have. OpenSSH is not added as a
  sixth download. We look at this again after the first Kindle test.
  Until then the laptop gets the message "The Kindle has no sftp. To copy files, use scp with -O".

## 2026-12-27: our own tools
**Nothing of this was on the Kindle.** The programs for the Kindle were built and looked at, but never started: this laptop cannot run them.

### The programs
- `laptop/build-tools.sh <empty folder>` downloads the five things, compares the checksums, builds, checks the results and puts them in `tools/kindle/`, which git ignores. All five
  downloads matched. Two builds in different folders gave the same files, byte for byte, so `laptop/tools.txt` holds their checksums and the install scripts insist on them.
- Zig works for LuaJIT's 32-bit helper programs. Its first use takes a minute or more.
- All four are ARM version 7, soft-float, and ask for GLIBC_2.4 only. They need `libc`, `libm`, `libdl`, `libutil` and the loader `ld-linux.so.3`. That `libutil.so.1` is on the Kindle was not
  checked; it is a part of glibc.
- Sizes: `luajit` 338 kB, `dropbear` 238 kB, `dropbearkey` 98 kB, `scp` 21 kB.
- Two things asked for a newer GLIBC, and neither needed it. LuaJIT wanted 2.7 for reading numbers from a file (`fscanf`); built with `_GNU_SOURCE` it takes the older one. `scp` wanted 2.8 because of the
  compiler's extra checks; one of its files is built without them.
- Dropbear is built without the code for password logins, and with its usual hardening. The options are in `laptop/dropbear-options.h`, the same for the tests.
- Our Lua code needs nothing of KOReader's LuaJIT: no `table.pack`, and the names used from `ffi.C` are all in the system library. The LuaJIT for the tests is the same commit, also without changes.

### In Inktop
- `kindle/inktop/tools.sh` is the one place that knows `inktop/tools/`. Pages, home and Remote copy from there to `/tmp` as before.
- Home and Remote each install all the programs; the last of the two to go removes them. The programs, licences and `list.txt` are compared with `laptop/tools.txt` before anything is copied.
- Version is now 0.4, because the parts and the home must be the same version.
- `koreader/` is left in: the reader itself, its history for the dashboard, Files hiding the folder, and Remote's fallback.

### Remote
- The server is first tried on 127.0.0.1, with the firewall closed: does it start, greet, and send its first packet. Only then is it started on the real address. This costs a few seconds more when
  turning on: about 5 in all in the tests.
- The list of laptops and the key are in folders only for their owner. The path is given to the server without `/tmp` in it: the original server checks every folder in the path, and `/tmp` is open to all.
- The Kindle's saved key is used as it is. A new one is made by `dropbearkey`, of the same kind and size.
- Fallback: if ours does not start or answer, KOReader's server is used, and the page and the log say so. It can also make a key the old way. All in one function, `use_koreaders`.

### Readers
- `reader=` can be `amazon`, `koreader` or `verso`. New installs get `amazon`; an existing setting stays. A settings file without the line now means Amazon's; before, it meant KOReader.
- With Amazon's reader, Read does what the tile Kindle does: it opens Amazon's home and stays away until Inktop is tapped.
- If the chosen reader is gone, a note says so **before** Amazon's opens, with Open and Cancel. Amazon's home would cover a note that comes after.
- System always shows the row Reader. A tap goes to the next one that is there.

### Tests on the laptop
- **Both full runs on the final files pass, one after the other: all 12 tests, 1161 checks, with KOReader's folder on the pretended Kindle and without it.** No other session was running a full test when
  they started.
- With KOReader's folder this was the first full run without a failure, after six with one or more.
- The runs, all on 2026-12-27. The tests were corrected between them, so they are not all of the same tests:

  | Run | Without KOReader | With KOReader |
  | --- | --- | --- |
  | 1 | Remote, browser and Gallery failed | the same, and dashboard and home |
  | 2 | passed | Gallery: a tap was lost |
  | 3 | | Remote: closed later than 6 s after the end. Pages: processor time |
  | 4 | | Remote, home, pages: seven checks about time and taps |
  | 5 | passed | pages: processor time |
  | 6 | | Gallery: "400 pictures" |
  | 7, final files | passed | passed |

- Run 1 failed mostly because tests were out of date: they did not load `tools.sh`, copied with `scp` without `-O`, or had limits shorter than turning on takes now.
- "400 pictures" was a mistake in the test, and has nothing to do with KOReader. It wanted at least 5 pictures on the first page, but how many fit depends on how the pictures fall into days, and so on the
  time of day: 4 at 21:09 and 03:09, 5 or 6 at 12:09 and 18:09. The test now uses a set hour.
- The other failures of runs 2 to 5 were about time or lost taps. Those that were repeated alone passed, and on a quiet laptop the processor time is the same with and without KOReader's folder. The likely
  cause is a busy laptop; **that is not proven**, and such a check can fail again.
- Changed in the tests because of that: Remote's parts run twelve at once, not all 19; the time-limit parts have longer limits, and Remote may take 9 seconds to close after the end instead of 6 (the watcher
  steps in after 10); the check for processor time looks up to eight times instead of four, with the same limit of 0.3 ms.
- Nothing in `kindle/` or `laptop/` was changed after run 5; only two tests were.
- New tests: a password, keyboard-interactive and no login at all are refused; an old key; open files on the drive; a list that others could change; the fallback for a server that cannot run, is missing or
  says nothing, and without a key; missing or different programs at installing; the readers.

### What only the Kindle can show
- That the four programs start at all. This is the first thing to try, from `/tmp`, beside the installed version.
- Speed and memory of the pages with our LuaJIT.
- A login from the laptop with the old key, "allow once", `scp -O`, sleep and the time limit with our server. Whether root's login shell there is one the server accepts; KOReader's server has the same check.
- How long turning on takes now.
- Read with Amazon's reader, and the note when a reader is gone.
