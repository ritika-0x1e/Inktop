# Research

Checked 2026-12-26 from published code and docs, not on this Kindle.

## Inkwell

Alternative: Inkwell, a complete replacement (own home, terminal, browser, notes, Wi-Fi, SSH over USB).
- For: finished, lightweight, supports the Paperwhite 4, has a way back to the normal Kindle.
- Against: drops Amazon's status bar, settings and browser; KOReader is not among its apps; its Paperwhite 4 reports are for
  5.16.10.0.1 and 5.18.1, not 5.15.1.1; some screen ghosting reports are still open.

### Update after the owner said they like Inkwell (2026-12-26)
Checked in Inkwell's source:
- Browser: text only (headings, paragraphs, lists, links). No pictures, no JavaScript, saves nothing. Searches with Bing.
- Has: home with icons, terminal, notes, Wi-Fi, settings, SSH over USB and Wi-Fi, dashboard, sleep-screen pictures, chess, Doom.
- Missing: Files app, home wallpaper, KOReader. Apps are listed in one text file, so ours can be added.
- Install adds one startup file, /etc/upstart/ownlinux.conf; uninstall removes it. Boot falls back to the normal Kindle after a failed start.
- Not reported on firmware 5.15.1.1. Recovery from a hang is untested by the Paperwhite 4 reporter.
Decision (2026-12-26): do not copy Inkwell. Build our own on Amazon's base; learn from Inkwell how to get things working (screen, touch, USB network, Wi-Fi, sleep), with the owner's own desktop look. If any of its MIT code is reused, credit it.

## Is it possible? (checked 2026-12-26, from published code and docs, not on this Kindle)

| Part | Verdict | Why |
| --- | --- | --- |
| SSH login | Yes | KOReader's SSH server; KOSSH2 already runs it from a library tap |
| SSH over the cable | Likely | UsbNetLite does it through Amazon's own USB switch; its release is for 5.16.3+, so test ours |
| Script for any laptop | Mostly | Linux, Mac and Windows have SSH; joining the same network, tapping Remote and the one-time key setup stay manual |
| Own home with Amazon's status bar | Yes | Window titles with `PC:T` keep the top bar |
| Home returns after an app or Home press | Unknown | No documented method found; patching Amazon's home is risky |
| Icons for KOReader, kTerm, Browser | Yes | All can be started by command |
| Icon for Amazon's Settings | Likely | Same method. The registered name is `com.lab126.booklet.settings`; opening it is not tested yet |
| Files, home wallpaper | Yes | Ordinary file access from our own app |
| Saving images in Amazon's browser | Probably not | Manuals list only book and text files; use "save image from link" |
| Lock screen picture or dashboard | Likely | Others do it, on newer firmware or with KOReader |
| Task app, simple games | Yes | Ordinary apps; must be built for `kindlepw2` (firmware below 5.16.3) |
| Open at power-on | Likely | Do last, with a way to skip |
| Smooth animation or video | No | E-ink refresh is slow |

## Small Linux distributions
Checked 2026-12-26 from published pages, not on this Kindle.
- PC distributions such as Puppy are made for Intel and AMD processors. They do not run on this 32-bit ARM Kindle.
- ARM ones can run beside Amazon's system through `chroot`: the whole distribution sits in one file and shares the Kindle's kernel.
- https://github.com/Sqrilizz/kindle-linux-chroot (MIT): 256 MB image by default for Alpine, 1024 MB for Debian. Its author tested
  only the basic Kindle 10th generation, and lists the Paperwhite 4 as expected to work but unverified.
- https://github.com/stefexec/kindle-alpine (MIT): lists the Paperwhite 4 on firmware 5.10 to 5.16 as supported. Not checked by us.
- Full desktops are tight in 512 MB of memory and are made for a mouse.
- Never plug in as a USB drive while the image is open: the storage can be corrupted, as https://github.com/schuhumi/alpine_kindle
  warns.
- Ready-made images can come with a known default password, so ours would be built without one.

Decision unchanged: Inktop stays our own light home on Amazon's interface.

## What others have built
- Inkwell: https://github.com/pragyaangaur/inkwell
- App list (games, music, flashcards, Pomodoro, drawing, text editor): https://github.com/KindleTweaks/Awesome-Kindle
- PaperGames, 103 offline games (needs firmware 5.16.4+, so not as packaged): https://github.com/muyouming/papergames-kpm
- Lock screen without KOReader (needs 5.16.3+, so only as a reference): https://github.com/chengandre/kindle-custom-screensaver
- Browser opener: https://github.com/xZenLabs/kindle-browser-scriptlet
- SSH using KOReader's server, over Wi-Fi: https://github.com/arisness/KOSSH2
- Status display: https://github.com/dennisreimann/kindle-display
- UsbNetLite: https://github.com/notmarek/kindle-usbnetlite
- KPP Patch: https://github.com/KindleModding/KPP_Patch
