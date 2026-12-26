# Inktop

**Inktop is a lightweight desktop environment for jailbroken Kindles, with a vintage, analogue feel.** It turns an e-reader into a small touch-driven Linux computer, designed around the limits of the hardware: a
16-shade e-ink screen that refreshes slowly, and less than 512 MB of memory.

A custom home screen takes the place of Amazon's library and recommendations, with a clock, app icons and a wallpaper you
choose. From there you can manage files, run commands in a terminal, browse the web, read in KOReader and keep track of daily
tasks. It runs on top of Amazon's interface instead of removing it, so the status bar, settings and Wi-Fi keep working.

Inktop also makes the Kindle reachable from a laptop. One tap turns on SSH over Wi-Fi, with key-only login and an approval
popup on the Kindle before anyone gets in. A private link over the USB cable is planned as a backup.

The project covers embedded Linux, e-ink interface design, USB networking and secure remote access.

## Status: early development

**Working now**
- Kindle Check, a read-only script that reports what a Kindle has. It has run on one Paperwhite 4.
- There is nothing ready to install yet. SSH over Wi-Fi is an early version that has run on that Kindle.

**Planned**
- Real windows for Remote, an approval popup for laptops, then SSH over the USB cable
- Home screen with wallpaper, clock, weather and icons, in place of Amazon's
- File manager, with "set as wallpaper"
- Browser that can save pictures
- Terminal with paste, and saved commands
- Lock-screen dashboard with clock, calendar and current book
- Daily tasks, synced with a phone

## Which Kindles
| Model | Firmware | State |
| --- | --- | --- |
| None yet | | |

The first target is the Paperwhite 10th generation (Paperwhite 4) on firmware 5.15.1.1.

You need a Kindle that is **already jailbroken**. This project does not do that; see https://kindlemodding.org.
[KOReader](https://koreader.rocks) must be installed too: Inktop uses its SSH server, and will use its Lua to draw windows.

## Risk
Changing a jailbroken Kindle can break it. Use this at your own risk, and never update the firmware without checking
that your jailbreak survives it. Not affiliated with Amazon.

## Uninstall
To be written together with the first part that can be installed. Every part will have its own uninstall.

## Credits
We learn from other people's Kindle projects. They are listed in [docs/credits.md](docs/credits.md).

## Folders
| Folder | What it holds |
| --- | --- |
| `docs/` | Plans, decisions and research. Start with [docs/plan.md](docs/plan.md) |
| `kindle/` | Files that go on the Kindle, laid out as on its USB drive |
| `laptop/` | Scripts that run on a laptop to connect |
| `tests/` | Checks that run on a computer |
| `CLAUDE.md` | Rules for Claude Code, which does the building |

## Licence
Not chosen yet. Until it is, you can read the code here, but please ask before reusing it.
