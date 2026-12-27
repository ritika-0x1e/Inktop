# Inktop

**Inktop is a lightweight desktop environment for jailbroken Kindles, with a vintage, analogue feel.** It turns an e-reader into a small touch-driven Linux computer, with a
home screen, files, a browser and SSH, made for a slow 16-shade e-ink screen and little memory. It runs on top of Amazon's interface instead of removing it, so the status bar, settings and Wi-Fi
keep working.

**This is early and for testers.** Version 0.2 has run on one Kindle since 27 December 2026. There is no release yet, and installing is by hand.

<!-- Picture 1: the home, light mode -->

## What it does
| Part | What it is | State |
| --- | --- | --- |
| Home | Clock in four styles, weather, your wallpaper, small tiles you can arrange. Comes back after you close an app | Tested on the Kindle |
| Remote | SSH from a laptop, over Wi-Fi or the USB cable | Tested on the Kindle. Its 2-hour limit was tested on a laptop only |
| Files | Browse, rename, move, copy, delete, zip, and your own small scripts as actions | Partly tried on the Kindle |
| Gallery | Pictures by date, set as wallpaper, rotate, find new wallpapers | Partly tried on the Kindle |
| System | Clock style, weather place, reader, saved commands, battery, memory and space | Partly tried on the Kindle |
| Browser | A light one for simple pages, without JavaScript. Can save pictures | Tested on a laptop only |
| Saved commands | Commands you tap instead of typing | Tested on a laptop only |
| Read | Opens KOReader or [Verso](https://github.com/ShaderCompilation/Verso). You choose in System when both are installed | Verso tested on the Kindle |
| Terminal | Opens [kTerm](https://github.com/bfabiszewski/kterm) for now | Its own app, not part of Inktop |
| Dashboard | A picture of the later lock screen, inside an app | Preview only |

**Known faults, being fixed:** in dark mode the wallpaper turns into a negative; typing on Inktop's keyboard is slow; Files and the Gallery let you change folders that belong to other apps, so be
careful with Move and Delete. Fixes for holding a tile, for flashing after a reader closes and for strange pictures in the Gallery are in the code, but not yet tried on the Kindle. The list is in
[docs/fixes.md](docs/fixes.md).

**Planned:** a live lock screen, install by one command, updates from an icon on the home, and our own terminal. The order is in [docs/plan.md](docs/plan.md).

<!-- Picture 2: Gallery or Files -->

## Daily
Daily keeps notes, exercise and a calendar, on the phone and later on the Kindle's lock screen. The phone app is built first, on its own: there is no sign-in and no sync yet, everything stays on
the phone, and it is not published. It is in [apps/daily](apps/daily).

## Which Kindles
| Model | Firmware | Tested |
| --- | --- | --- |
| Paperwhite 10th generation (Paperwhite 4) | 5.15.1.1 | See the table above |

Everything else is untested. There, Inktop says so on the screen and stops without changing anything.

## What you need
- A Kindle from this table that is **already jailbroken**. Inktop does not do that; see [kindlemodding.org](https://kindlemodding.org).
- [KOReader](https://koreader.rocks) on it, even if you read in something else: Inktop still borrows a few small programs from it. Version 4 will bring its own.
- kTerm, if you want the Terminal tile to work.
- A computer with a shell and `git`. The scripts were used on Linux only.

## Install
1. Get the code: `git clone https://github.com/ritika-0x1e/Inktop.git`, then `cd Inktop`.
2. Plug the Kindle in and copy its whole drive somewhere safe. The copy holds your books and notes, so keep it out of this folder.
3. Install the home first, then the parts you want. Set `K` to the folder where the Kindle's drive appears:
   ```bash
   K="/path/to/the/Kindle/drive"
   ./laptop/install-home.sh "$K"
   ./laptop/install-files.sh "$K"       # Files and the Gallery
   ./laptop/install-remote.sh "$K"
   ./laptop/install-browser.sh "$K"
   ./laptop/install-commands.sh "$K"
   ./laptop/install-dashboard.sh "$K"   # only a preview
   ```
4. Eject, unplug, and tap **Inktop** in the Kindle's library.

Nothing starts when the Kindle is switched on. After a restart you have the normal Kindle, until you tap Inktop in the library again.

**To update:** `git pull`, run the same scripts again, and restart the Kindle. Settings, wallpapers, keys and your own scripts stay.

## Back to the normal Kindle
- Tap the tile **Kindle**. Amazon's home stays until you tap Inktop again.
- If something hangs, hold the power button for about 40 seconds. The Kindle restarts without Inktop.
- To keep Inktop's home from opening at all, put an empty file named `DESKTOP_OFF` at the top of the Kindle's drive, beside the folder `documents`.

## Connect from a laptop
1. Put both on the same Wi-Fi. A Paperwhite 4 sees only 2.4 GHz networks.
2. On the Kindle, open **Remote** and turn it on. It shows an address.
3. On the laptop, in this folder, use that address: `./laptop/connect.sh 192.0.2.10`
4. The first time, both screens show a code. If they match, tap **Allow once** or **Always allow** on the Kindle.

To copy a file: `scp -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/`. The USB cable works too, from Linux with NetworkManager. More in [docs/connect.md](docs/connect.md).

<!-- Picture 3: Remote's approval popup, with a made-up address and code -->

## Safety and privacy
- **Remote is off** until you turn it on. It accepts keys only, never a password, and asks on the Kindle before a new laptop gets in. It turns off after 30 minutes with nobody connected, and after
  2 hours in any case.
- An allowed laptop can do everything on the Kindle, so allow only your own.
- **Inktop has no accounts and no tracking.** It uses the internet only for this:
  - the weather, from [Open-Meteo](https://open-meteo.com), once you have chosen a place, which is rounded to about 11 km. The search for a place sends the name you type;
  - finding wallpapers on [Wallhaven](https://wallhaven.cc), only when you search;
  - the pages you open in the browser, and links you save in Files.
- **Being built:** protection for the folders of other apps and of the system in Files and the Gallery.

**Risk:** changing a jailbroken Kindle can break it. Use this at your own risk, and never update the firmware without checking that your jailbreak survives it.

## Uninstall
Each part has its own script in `laptop/`, such as `./laptop/uninstall-files.sh "$K"`. They ask before removing settings, keys and wallpapers. Turn Remote off before removing it, and uninstall the home
last.

## Folders
| Folder | What it holds |
| --- | --- |
| `docs/` | Plans, decisions and research. Start with [docs/plan.md](docs/plan.md) |
| `kindle/` | Files that go on the Kindle, laid out as on its USB drive |
| `laptop/` | Scripts that run on a laptop: install, uninstall and connect |
| `apps/daily/` | Daily: the phone app, what it shares with the Kindle, and its tests |
| `tests/` | Checks that run on a computer. `tests/kindle/` has small checks for the Kindle itself |
| `CLAUDE.md` | Rules for Claude Code, which does the building |

## Credits
We learn from other people's Kindle projects. They are listed, with the fonts and data we use, in [docs/credits.md](docs/credits.md). Inktop is not affiliated with Amazon.

## Licence
Not chosen yet. Until it is, you can read the code here, but please ask before reusing it.
