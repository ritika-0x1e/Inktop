# Plan

Current step: **1. Remote**. Step 0 was finished on 2026-12-26.

| Step | What | Done when |
| --- | --- | --- |
| 0 | Kindle Check: read model, USB network support, app names | `check.txt` is read and `device.md` is updated |
| 1 | [Remote](connect.md): SSH from a laptop, with its own windows. See the parts below | Version 1: the "Done when" list in `connect.md`. Whole step: a laptop that never connected before gets a terminal by following the guide |
| 2 | [Home](home.md): wallpaper and icons, opened by hand | It opens from the library, every icon works, and a restart returns the normal Kindle |
| 3 | [Files](files.md): folders, files, pictures, "set as wallpaper", and actions that can be added later | A picture copied over becomes the wallpaper without typing, and a new action copied into the actions folder shows up in Files without rebuilding or restarting it |
| 4 | Browser: Amazon's first, then a light one that shows and saves pictures | A picture saved from a page can be set as wallpaper |
| 5 | Our home takes over from Amazon's, then opens at power-on | Only after the hand-opened home has run several days without problems and the owner says go. `DESKTOP_OFF` at the top of the drive skips it, tested first |
| 6 | Send to Kindle: links and pictures from the laptop | A pasted link opens on the Kindle |
| 7 | Saved commands to tap, and our own terminal with paste | No long command has to be typed on the Kindle |
| 8 | Try KOBrowser: about 300 MB of memory, brings its own libraries, untested on this Kindle | We know whether it is usable |
| 9 | [Dashboard](dashboard.md) on the lock screen: clock, calendar, currently reading | The locked Kindle shows all three, and the battery cost is measured |
| 10 | Daily task app with its phone version, then its dashboard widgets | To be decided from the [task app notes](ideas.md#task-app) first |
| 11 | Games and extras | |

## Step 1 in parts
1. SSH over Wi-Fi: works on the Kindle over home Wi-Fi.
2. First-window test, from [ui.md](ui.md). **This is next.**
3. Remote's screens on the shared window base.
4. The tests still open: off by tap, phone hotspot, changed address, cable plugged in while on, the 30-minute timeout, staying awake,
   uninstall.
5. Approval popup, together with the Laptops list that can remove a laptop.
6. The cable as a backup.

## Sharing
- Licence: to be chosen later, before the first release.
- After step 1: publish the code as "early, for testers".
- After step 2: first release, one zip to copy to the Kindle, with install and uninstall from the library.
- Later: a KPM package, so it installs from the Kindle's search bar.

Approach: Amazon's base keeps running (status bar, Wi-Fi, settings, sleep). Our home sits in front of it.
