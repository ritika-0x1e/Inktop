# Plan

**Two current steps, side by side**, each for its own Claude Code session. The owner asked for this on 2026-12-27.

| Current step | Brief | Works only in | Log |
| --- | --- | --- | --- |
| Version 2: Remote's time limit, then pages that end with their window. Both built, waiting for the Kindle | [connect.md](connect.md#to-build-the-time-limit), [ui.md](ui.md#to-build-a-page-ends-with-its-window) | `kindle/`, `laptop/`, `tests/` | `docs/build-log.md` |
| Version 3, first part: Daily, the phone app alone | [daily-build-1.md](daily-build-1.md) | `apps/daily/`, `.github/workflows/daily-phone.yml` | `apps/daily/BUILD-LOG.md` |

Then **step 2, Home**: version 2, with both additions, goes to the Kindle in one go, for the test in [morning-test.md](morning-test.md). Steps 0 and 1 were finished on 2026-12-26, apart from the time limit.

First versions of steps 2, 3 and 4, the dashboard picture of step 6 and the saved commands of step 8 were built on a laptop in the night
to 2026-12-27. The owner opened them on the Kindle that morning and asked for changes. **Version 2 with those changes is built and passes its tests on the
laptop; it has not been on the Kindle yet**, so none of these steps is done.

## Versions
Decided by the owner on 2026-12-27.

| Version | What is in it | Steps below |
| --- | --- | --- |
| 2 | Home, Files, Gallery, Browser, System, saved commands, Remote with its time limit, and [pages that end with their window](ui.md#to-build-a-page-ends-with-its-window) | 1 to 4, 8 in part |
| 3 | [Daily](daily.md) on the phone and the Kindle, the live lock screen and dashboard, Set as dashboard in the Gallery, the calendar widget. [Daily build 1](daily-build-1.md) is its first part | 5 and 6 |
| 4 | The [public release](release.md): install by a command, choosing the parts, update icon, README. KOReader is required | Sharing |
| 5 | The second release: KOReader is optional, more readers to choose from | Sharing |

Starting at power-on belongs to no version and waits for the owner's go.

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
- Licence: the owner thinks about it, perhaps MIT, once version 5 is tested.
- After step 1: publish the code as "early, for testers".
- Version 4: [releases and updates](release.md). A command in the Kindle's search bar for the first install, then an update icon on the home, with no copying by hand.

Approach: Amazon's base keeps running (status bar, Wi-Fi, settings, sleep). Our home sits in front of it.
