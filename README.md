# Inktop

**Inktop is a lightweight desktop environment for jailbroken Kindles, with a vintage, analogue feel.** It turns an e-reader into a small touch-driven Linux computer, designed around the limits of the hardware: a
16-shade e-ink screen that refreshes slowly, and less than 512 MB of memory.

A custom home screen takes the place of Amazon's library and recommendations, with a clock, app icons and a wallpaper you
choose. From there you can manage files, run commands in a terminal, browse the web, read in KOReader and keep track of daily
tasks. It runs on top of Amazon's interface instead of removing it, so the status bar, settings and Wi-Fi keep working.

Inktop also makes the Kindle reachable from a laptop. One tap turns on SSH over Wi-Fi, with key-only login and an approval
popup on the Kindle before anyone gets in. A private link over the USB cable is the backup.

The project covers embedded Linux, e-ink interface design, USB networking and secure remote access.

## Status: early development

**Working now**
- Remote: SSH over Wi-Fi or the USB cable, with an approval popup and a list of allowed laptops. Tested on that Kindle.

**Built, tested on a laptop only**
- Home screen with wallpaper, clock, weather and icons, in place of Amazon's until a restart
- File manager, with actions you can add as small scripts
- Gallery that sets a picture as wallpaper and finds new ones
- A light browser that can save pictures
- Saved commands, and a preview of the dashboard

**Planned**
- Terminal with paste
- Lock-screen dashboard with clock, calendar and current book
- Daily tasks, synced with a phone

## Which Kindles
| Model | Firmware | State |
| --- | --- | --- |
| None yet | | |

The first target is the Paperwhite 10th generation (Paperwhite 4) on firmware 5.15.1.1.

You need a Kindle that is **already jailbroken**. This project does not do that; see https://kindlemodding.org.
[KOReader](https://koreader.rocks) must be installed too: Inktop uses its SSH server, and its Lua to draw windows.

## Risk
Changing a jailbroken Kindle can break it. Use this at your own risk, and never update the firmware without checking
that your jailbreak survives it. Not affiliated with Amazon.

## Uninstall
Every part has its own uninstall script in `laptop/`, such as `./laptop/uninstall-home.sh /path/to/the/Kindle/drive`. They ask before
removing settings, keys and wallpapers. Uninstall the home last, and turn Remote off before removing it.

## Credits
We learn from other people's Kindle projects. They are listed in [docs/credits.md](docs/credits.md).

## Folders
| Folder | What it holds |
| --- | --- |
| `docs/` | Plans, decisions and research. Start with [docs/plan.md](docs/plan.md) |
| `kindle/` | Files that go on the Kindle, laid out as on its USB drive |
| `laptop/` | Scripts that run on a laptop: install, uninstall and connect |
| `tests/` | Checks that run on a computer. `tests/kindle/` has small checks for the Kindle itself, such as Kindle Check, which only reads |
| `CLAUDE.md` | Rules for Claude Code, which does the building |

## Licence
Not chosen yet. Until it is, you can read the code here, but please ask before reusing it.
