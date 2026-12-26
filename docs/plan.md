# Plan

Current step: **0. Kindle Check**

| Step | What | Done when |
| --- | --- | --- |
| 0 | Kindle Check: read model, USB network support, app names | `check.txt` is read and `device.md` is updated |
| 1 | [Connect](connect.md): SSH over home Wi-Fi first for building, then the USB cable, with approval on the Kindle | A laptop that never connected before gets a terminal by following the guide |
| 2 | [Home](home.md): wallpaper and icons, opened by hand | It opens from the library, every icon works, and a restart returns the normal Kindle |
| 3 | Files: folders, files, pictures, "set as wallpaper" | A picture copied over becomes the wallpaper without typing |
| 4 | Browser: Amazon's first, then a light one that shows and saves pictures | A picture saved from a page can be set as wallpaper |
| 5 | Our home takes over from Amazon's, then opens at power-on | Only after the hand-opened home has run several days without problems and the owner says go. `DESKTOP_OFF` at the top of the drive skips it, tested first |
| 6 | Send to Kindle: links and pictures from the laptop | A pasted link opens on the Kindle |
| 7 | Saved commands to tap, and our own terminal with paste | No long command has to be typed on the Kindle |
| 8 | Try KOBrowser: about 300 MB of memory, brings its own libraries, untested on this Kindle | We know whether it is usable |
| 9 | Daily task app, then its dashboard on the lock screen | To be described in `ideas.md` first |
| 10 | Games and extras | |

## Sharing
- Licence: to be chosen later, before the first release.
- After step 1: publish the code as "early, for testers".
- After step 2: first release, one zip to copy to the Kindle, with install and uninstall from the library.
- Later: a KPM package, so it installs from the Kindle's search bar.

Approach: Amazon's base keeps running (status bar, Wi-Fi, settings, sleep). Our home sits in front of it.
