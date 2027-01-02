# Plan

Version 2 is on the owner's Kindle since 2026-12-27, and the first tests worked: closing Remote's page, Amazon's home and back, Verso and back.
The owner's test goes on, and what it finds is in [fixes.md](fixes.md). The rest of [morning-test.md](morning-test.md) is still to do. Starting at power-on waits for the owner.

## Three tracks
The owner asked for these side by side on 2026-12-27, each with its own Claude Code session. **For each session, "the current step" is the one row that its prompt names.** It reads that
brief, touches only what the row allows, and leaves the others alone.

| Track | Brief | Folder and branch | May change | Log |
| --- | --- | --- | --- | --- |
| Version 3, part 2: Daily on the phone in the approved look | [daily-build-2.md](daily-build-2.md) | `inktop`, `main` | `apps/daily/`, `.github/workflows/daily-phone.yml` | `apps/daily/BUILD-LOG.md` |
| Fixes, the newest round in the brief, now the hotfix for the power button | [fixes.md](fixes.md) | `inktop`, `main` | `kindle/`, `laptop/`, `tests/` | `docs/build-log.md` |
| Draw, the whole app in one go, now (the owner's decision, 2026-12-28). The Draw Test was tried on 2026-12-28, its result is in draw.md. Also the Gallery's Folder view | [draw.md](draw.md), and for the Gallery "Date or Folder" in [files.md](files.md#gallery) | `inktop`, `main` | `apps/draw/`, `kindle/`, `laptop/`, `tests/`, `docs/design/icons/draw-*.svg` | `docs/build-log.md` |
| Version 3, part 3: the Lock Test for Daily on the Kindle. It is copied to the Kindle and run there only after the owner's word | "Lock screen test" in [daily-kindle.md](daily-kindle.md#lock-screen-test) | `inktop`, `main` | `tests/kindle/Lock Test.sh`, `tests/test-lock.py`, `apps/daily/kindle/fonts/`, in `laptop/parts.sh` only the list of old items | `docs/build-log.md` |
| Version 3, part 4: Daily on the phone with Google Drive, LeetCode and expenses. Part A first, then stop. The builder never deploys or publishes | [daily-build-3.md](daily-build-3.md) | `inktop`, `main` | `apps/daily/` without `kindle/` and `design/`, `.github/workflows/daily-phone.yml` | `apps/daily/BUILD-LOG.md` |
| Version 4, part 1: our own tools | [own-tools.md](own-tools.md) | `inktop-v4`, a second folder beside the first, `version-4` | `kindle/`, `laptop/`, `tests/`, `.gitignore` | `docs/build-log-v4.md` |

- **Daily on the Kindle:** design approved by the owner on 2027-01-02, the lock screen test is next, as a row above. See [daily-kindle.md](daily-kindle.md).
- The Kindle gets only what is on `main`, so half-finished version 4 work never reaches it.
- Fixes come into `version-4` by merging `main` into it. Version 4 comes into `main` when it is finished, checked and wanted.
- Version 4 keeps away from what the fixes change where it can: `kindle/inktop/home/front.lua`, and the refreshing of Remote's page.
- Only one full test run at a time on the laptop: the window tests lose taps when it is busy. Before a full run, wait until no other `run-all.sh` is running.
- The second folder has only what git knows. Not in it: `CLAUDE.local.md` and `wallpapers/`, which the owner copies over, and the two programs the tests need, which are outside
  both folders and named by `INKTOP_TEST_LUAJIT` and `INKTOP_TEST_DROPBEAR`. Without the wallpapers 7 checks are left out; without the two programs the tests stop at once.
- All git commands that change something are the owner's.

## Versions
Decided by the owner on 2026-12-27.

| Version | What is in it | Steps below |
| --- | --- | --- |
| 2 | Home, Files, Gallery, Browser, System, saved commands, Remote with its time limit, and [pages that end with their window](ui.md#to-build-a-page-ends-with-its-window) | 1 to 4, 8 in part |
| 3 | [Daily](daily.md) on the phone and the Kindle, the live lock screen and dashboard, the list of [books in progress](daily.md#books-in-progress), Set as dashboard in the Gallery, the calendar widget. [Daily build 1](daily-build-1.md) is its first part | 5 and 6 |
| 4 | [Our own tools](own-tools.md) first, then the [public release](release.md): install by a command, choosing the parts, Amazon's reader as default with KOReader and Verso to choose, update icon, README | Sharing |
| 5 | The second release: open. More readers can be added | Sharing |

Faults found while testing are in [fixes](fixes.md) and belong to no version. Neither does starting at power-on, which waits for the owner's go.

## Steps
| Step | What | Done when |
| --- | --- | --- |
| 0 | Kindle Check: read model, USB network support, app names | `check.txt` is read and `device.md` is updated |
| 1 | [Remote](connect.md): SSH from a laptop, with its own windows. See the parts below | Version 1: the "Done when" list in `connect.md`. Whole step: a laptop that never connected before gets a terminal by following the guide |
| 2 | [Home](home.md) with the basics: wallpaper, clock, weather, and icons for what is already on the Kindle. First in place of Amazon's home until a restart, then at power-on. See the parts below | Our home is what you see after a restart and after closing any app, and `DESKTOP_OFF` brings Amazon's back |
| 3 | [Files](files.md): folders, files, pictures, "set as wallpaper", a wallpaper picker, and actions that can be added later | A picture copied over becomes the wallpaper without typing, and a new action copied into the actions folder shows up in Files without rebuilding or restarting it |
| 4 | [Browser](browser.md): a light one that shows and saves pictures. Amazon's is on the home from step 2 | A picture saved from a page can be set as wallpaper |
| 5 | [Daily](daily.md): notes, exercise, calendar, LeetCode and expense totals, on the Kindle and the phone | Both show the same data, and a change on one appears on the other |
| 6 | [Dashboard](dashboard.md) on the lock screen: clock, calendar, currently reading, then the task app's widgets | The locked Kindle shows the first three, and the battery cost is measured |
| 7 | Send to Kindle: links and pictures from the laptop | A pasted link opens on the Kindle |
| 8 | Saved commands to tap, and our own terminal with paste | No long command has to be typed on the Kindle |
| 9 | Try KOBrowser: about 300 MB of memory, brings its own libraries, untested on this Kindle | We know whether it is usable |
| 10 | Games and extras | |

## Step 1: done on 2026-12-26
Remote works on the Kindle over Wi-Fi, a phone hotspot and the cable, with the approval popup. What was tested and the known limits are in
[connect.md](connect.md) and `build-log.md`.

## Step 2 in parts
How to build it, part by part, with checks: [home-plan.md](home-plan.md).
Version 2: [version-2-plan.md](version-2-plan.md).

The owner proposed on 2026-12-26 to replace Amazon's home first and add the rest one by one. The details are set by the planning
chat; the owner can change them.
- **2a. Takeover test: done, our page comes back by itself**, and the owner accepts the speed. The last version was not tried with KOReader.
  What is still to try is in [home-plan.md](home-plan.md#part-1-takeover-test).
- **2b. First version: built**, from [home.md](home.md). Opened by tapping Inktop in the library. It had a separate switch, Inktop Takeover;
  version 2 has none and always comes back until the next restart.
- **2c. At power-on.** Only after 2b has run several days without problems and the owner says go. `DESKTOP_OFF` is tested first, and
  after a failed start the normal Kindle opens.

- **2d. Version 2 from the owner's first test** on the Kindle, 2026-12-27: first version installed, opened and tried by touch, KOReader not tried.
  **Version 2 is built on the laptop**, all nine parts.
  Small square tiles with line icons on a grid the owner can rearrange, always back to Inktop after an app, one browser, a [Gallery](files.md#gallery) by date with a wallpaper search,
  and System with the commands and the weather place.
  See [home](home.md#version-2-from-the-owners-test-on-2026-12-27) and [browser](browser.md#version-2-from-the-owners-test-on-2026-12-27).
- **Clean-up:** a Kindle gets only what it needs to run. Check scripts and test programs are in `tests/kindle/` and never installed. Uninstall and update also remove what an
  older version left behind: the takeover item, the old tiles and our check output.
- **Reader:** the owner chose on 2026-12-27 to try [Verso](device.md#verso-a-second-reader-068-copied-on-2026-12-27) and keep KOReader for now. If KOReader
  stays, one gesture should close it. Inktop and Remote use KOReader's `luajit`, `dropbear` and `libz.so.1`, so it cannot be deleted before Inktop has
  its own copies.

Files may start while 2b is being tried for those days.

**Overnight run, asked for by the owner on 2026-12-26:** build everything except the task app on the laptop, Files and the browser if
there is time; the owner tests on the Kindle in the morning. For that run the rule "stop after each part" does not apply. Order: home
page, icons, weather and System, takeover, install scripts, [keyboard](ui.md#keyboard), [Files](files.md), [browser](browser.md),
[dashboard](dashboard.md) picture, saved commands. Nothing starts at power-on, and nothing is copied to the Kindle.

## Sharing
- Licence: the owner thinks about it, perhaps MIT, once version 4 is tested.
- After step 1: publish the code as "early, for testers".
- Version 4: [releases and updates](release.md). A command in the Kindle's search bar for the first install, then an update icon on the home, with no copying by hand.

Approach: Amazon's base keeps running (status bar, Wi-Fi, settings, sleep). Our home sits in front of it.
