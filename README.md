# Inktop

**Inktop is a lightweight desktop environment for jailbroken Kindles, with a vintage, analogue feel.** It turns an e-reader into a small touch-driven Linux computer: a custom home screen, files and system tools, SSH over Wi-Fi and USB with approval on the Kindle, and optional custom apps you can build and add as you like.

It runs on top of Amazon's interface instead of removing it, so the status bar, settings and Wi-Fi keep working.

It is made and tried on **one Kindle: a Paperwhite 10th generation (Paperwhite 4) with firmware 5.15.1.1**. The Kindle must **already be jailbroken**. Inktop does not do that; see [kindlemodding.org](https://kindlemodding.org). On any other model or firmware Inktop says so on the screen and stops
without changing anything.

**This is early and for testers.** There is no release yet, and installing is by hand.

## Done
In the code now. What was tried on a Kindle and what only on a laptop is in the table.

| Part | What it is | Tried on the Kindle |
| --- | --- | --- |
| Home | Clock, weather, your wallpaper and small tiles you can arrange. It comes back after you close an app, and every page has a Home button | Yes |
| Dark mode | Follows the Kindle's own setting. Pictures keep their colours | Yes |
| Files and pictures | Browse, move, copy, delete and zip; pictures by date or by folder, wallpapers, and your own small scripts as actions | Pictures yes, except by folder. Files partly |
| System | Clock style, place for the weather, reader, battery, memory and space | Yes |
| Remote | SSH from a laptop, over Wi-Fi or the USB cable, with approval on the Kindle | Yes, except its 2-hour limit |
| Reading | Opens [KOReader](https://koreader.rocks) or [Verso](https://github.com/ShaderCompilation/Verso), which are apps of their own | Yes |
| Terminal | Opens [kTerm](https://github.com/bfabiszewski/kterm) | An app of its own, not part of Inktop |
| Browser and saved commands | Simple pages without JavaScript, and commands you tap instead of typing | No, on a laptop only |
| Draw | The first custom app: drawing with a finger | No, on a laptop only |

Files and pictures protect the folders of other apps and of the system. That was tested on a laptop only, so be careful with Move and Delete. Faults and open tests: [docs/fixes.md](docs/fixes.md).

## Coming soon
- **Nothing borrowed from KOReader any more.** Inktop brings its own small programs, and KOReader becomes a choice. Built and tested on a laptop on the branch `version-4`, not yet on a Kindle and not in `main`.
- **Amazon's own reader** as a choice for reading, and the default for new installs. On the same branch.
- **Install by one command,** choosing only the parts you want.
- **Updates from the home:** an icon appears when there is a new release.
- **A live lock screen** with a clock, a calendar and what you are reading.
- **Our own terminal,** with paste.

The last four are planned, not built. The order is in [docs/plan.md](docs/plan.md).

## Custom apps
Apps are optional. Inktop works without them, and you add only the ones you want.

Each app is a folder of its own in [apps](apps), with its code, its tile and `parts.txt`, the list of what goes to the Kindle. One pair of scripts installs, updates and removes any of them, so a new app needs no new installer. What you made with an app stays when you remove it. Install or update the home first, also after a `git pull`, because the apps use its files: `install-app.sh` refuses when the home on the Kindle is another version. With `K` set as in [Install](#install):
```bash
./laptop/install-home.sh "$K"
./laptop/install-app.sh <name> "$K"
./laptop/uninstall-app.sh <name> "$K"
```
`<name>` is the app's folder, such as `draw`. Installing the home again also updates the apps that are on the Kindle.

**Only a tile:** a small text file in `inktop/apps/` on the Kindle, with a name, an icon and the command it runs. The ones in [kindle/inktop/apps](kindle/inktop/apps) show how. Your own tiles stay when you update. The command runs with full rights, so add only what you trust.

## Folders
| Folder | What it holds |
| --- | --- |
| `kindle/` | The system parts of Inktop, laid out as on the Kindle's USB drive |
| `apps/` | Optional apps and games, each in its own folder |
| `laptop/` | Scripts that run on a laptop: install, uninstall and connect |
| `tests/` | Checks that run on a computer. `tests/kindle/` has small checks for the Kindle itself |
| `docs/` | Plans, decisions and research. Start with [docs/plan.md](docs/plan.md) |
| `CLAUDE.md` | Rules for Claude Code, which does the building |

## Install
You need:
- the Kindle named above, already jailbroken;
- [KOReader](https://koreader.rocks) on it, even if you read in something else, because Inktop borrows a few small programs from it until version 4;
- kTerm, if you want the Terminal tile to work;
- a computer with a shell and `git`. The scripts were used on Linux only.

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

The home starts with a plain page. Set a picture as wallpaper in the Gallery. Nothing starts when the Kindle is switched on: after a restart you have the normal Kindle, until you tap Inktop again.

### Update
Run `git pull`, then the same scripts again, and restart the Kindle. Settings, wallpapers, keys and your own scripts stay.

### Uninstall
Each part has its own script. Turn Remote off before removing it, and remove the home last. Custom apps have [their own script](#custom-apps):
```bash
./laptop/uninstall-dashboard.sh "$K"
./laptop/uninstall-commands.sh "$K"
./laptop/uninstall-browser.sh "$K"
./laptop/uninstall-remote.sh "$K"
./laptop/uninstall-files.sh "$K"
./laptop/uninstall-home.sh "$K"
```
They ask before removing settings, saved links, wallpapers and the list of allowed laptops.

### Back to the normal Kindle
- Tap the tile **Kindle**. Amazon's home stays until you tap Inktop again.
- If something hangs, hold the power button for about 40 seconds. The Kindle restarts without Inktop.
- To keep Inktop's home from opening at all, put an empty file named `DESKTOP_OFF` at the top of the Kindle's drive, beside the folder `documents`.

## Connect from a laptop
1. Put both on the same Wi-Fi. A Paperwhite 4 sees only 2.4 GHz networks.
2. On the Kindle, open **Remote** and turn it on. It shows an address.
3. On the laptop, in this folder, use that address: `./laptop/connect.sh 192.0.2.10`
4. The first time, both screens show a code. If they match, tap **Allow once** or **Always allow** on the Kindle.

To copy a file: `scp -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/`. The USB cable works too, from Linux with NetworkManager. The guide is [docs/connect.md](docs/connect.md).

## Safety and privacy
- **Remote is off** until you turn it on. It accepts keys only, never a password, and asks on the Kindle before a new laptop gets in. It turns off after 30 minutes with nobody connected, after
  2 hours in any case, and when the Kindle is locked.
- An allowed laptop can do everything on the Kindle, so allow only your own.
- **Inktop has no accounts and no tracking.** It uses the internet only for this:
  - the weather, from [Open-Meteo](https://open-meteo.com), once you have chosen a place, which is rounded to about 11 km. The search for a place sends the name you type;
  - finding wallpapers on [Wallhaven](https://wallhaven.cc), only when you search;
  - the pages you open in the browser, and links you save in Files.

## What it never does
- It does not change the firmware or update it, and it does not change, patch or remove Amazon's apps or system files.
- Its own files are in `inktop/` and `documents/` on the Kindle's drive. Pictures you save go to `pictures/`, and files you handle in Files stay where you put them. It runs from a copy in temporary memory, which a restart clears.
- It does not start by itself when the Kindle is switched on.

**Use it at your own risk.** There is no warranty. Changing a jailbroken Kindle can break it, and may end Amazon's warranty. Never update the firmware without checking that your jailbreak survives it.

## Tests
The tests run on Linux, on a folder that stands in for the Kindle. They need Python 3 with Pillow, Xephyr, GTK 2, a `luajit` program, and an SSH server built once by a script here, which downloads its source:
```bash
tests/build-dropbear.sh /an/empty/folder
INKTOP_TEST_DROPBEAR=/an/empty/folder INKTOP_TEST_LUAJIT=/path/to/luajit tests/run-all.sh
```
Passing on a computer is not the same as working on a Kindle. What was tried where is in [docs/build-log.md](docs/build-log.md).

## Credits
We learn from other people's Kindle projects. They are listed, with the fonts and data we use, in [docs/credits.md](docs/credits.md). Inktop is not affiliated with Amazon.

## Licence
Not chosen yet. Until it is, you can read the code here, but please ask before reusing it.
