# Plan

Current step: **1. Remote**. Step 0 was finished on 2026-12-26.

| Step | What | Done when |
| --- | --- | --- |
| 0 | Kindle Check: read model, USB network support, app names | `check.txt` is read and `device.md` is updated |
| 1 | [Remote](connect.md): SSH from a laptop, with its own windows. See the parts below | Version 1: the "Done when" list in `connect.md`. Whole step: a laptop that never connected before gets a terminal by following the guide |
| 2 | [Home](home.md) with the basics: wallpaper, clock, weather, and icons for what is already on the Kindle. First in place of Amazon's home until a restart, then at power-on. See the parts below | Our home is what you see after a restart and after closing any app, and `DESKTOP_OFF` brings Amazon's back |
| 3 | [Files](files.md): folders, files, pictures, "set as wallpaper", a wallpaper picker, and actions that can be added later | A picture copied over becomes the wallpaper without typing, and a new action copied into the actions folder shows up in Files without rebuilding or restarting it |
| 4 | Browser: a light one that shows and saves pictures. Amazon's is on the home from step 2 | A picture saved from a page can be set as wallpaper |
| 5 | Daily task app with its phone version | To be decided from the [task app notes](ideas.md#task-app) first |
| 6 | [Dashboard](dashboard.md) on the lock screen: clock, calendar, currently reading, then the task app's widgets | The locked Kindle shows the first three, and the battery cost is measured |
| 7 | Send to Kindle: links and pictures from the laptop | A pasted link opens on the Kindle |
| 8 | Saved commands to tap, and our own terminal with paste | No long command has to be typed on the Kindle |
| 9 | Try KOBrowser: about 300 MB of memory, brings its own libraries, untested on this Kindle | We know whether it is usable |
| 10 | Games and extras | |

## Step 1 in parts
1. SSH over Wi-Fi: works on the Kindle over home Wi-Fi.
2. First-window test: done, results in [ui.md](ui.md).
3. Remote's screens on the shared window base: running on the Kindle.
4. Off by tap: passed. Still open: phone hotspot, changed address, cable plugged in while on, the 30-minute timeout, staying awake,
   uninstall.
5. Approval popup, together with the Laptops list that can remove a laptop: installed on the Kindle, not used there yet.
6. The cable as a backup. The owner told Claude Code on 2026-12-26 to finish it now, together with the rest of Remote. Installed, never switched on this Kindle yet. The drive
   rules in [connect.md](connect.md) still apply: never switch while a computer has the drive open.

## Step 2 in parts
How to build it, part by part, with checks: [home-plan.md](home-plan.md).

The owner proposed on 2026-12-26 to replace Amazon's home first and add the rest one by one. The details are set by the planning
chat; the owner can change them.
- **2a. Takeover test**, small and thrown away afterwards, before anything is designed. The questions are in
  [home.md](home.md#takeover-test). This is the biggest unknown. Nothing starts at power-on.
- **2b. First version**, from [home.md](home.md). Opened once by tapping Inktop in the library; from then on it is in place of Amazon's
  home until the next restart.
- **2c. At power-on.** Only after 2b has run several days without problems and the owner says go. `DESKTOP_OFF` is tested first, and
  after a failed start the normal Kindle opens.

Files may start while 2b is being tried for those days.

## Sharing
- Licence: to be chosen later, before the first release.
- After step 1: publish the code as "early, for testers".
- After step 2: first release, one zip to copy to the Kindle, with install and uninstall from the library.
- Later: a KPM package, so it installs from the Kindle's search bar.

Approach: Amazon's base keeps running (status bar, Wi-Fi, settings, sleep). Our home sits in front of it.
