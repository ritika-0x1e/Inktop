# Decisions

All by the owner unless marked "proposed".

| Date | Decision |
| --- | --- |
| 2026-12-26 | Keep Amazon's status bar, Wi-Fi and account settings. Amazon's home, library and recommendations are not wanted |
| 2026-12-26 | Light, static, vintage feel, with icons and simple wallpapers |
| 2026-12-26 | Do not copy Inkwell. Learn from it how to get things working; the look is our own |
| 2026-12-26 | Home is a wallpaper home: picture behind, icons on top |
| 2026-12-26 | Any laptop can connect by cable with an easy script and a guide |
| 2026-12-26 | The Kindle asks for approval when a laptop connects |
| 2026-12-26 | Daily use works by touch. SSH is for building and big changes |
| 2026-12-26 | Build on Amazon's interface instead of trying Inkwell first (decision card) |
| 2026-12-26 | The planning chat owns `docs/` except `build-log.md`. Claude Code writes code and `docs/build-log.md` |
| 2026-12-26 | Make it public and usable by other people |
| 2026-12-26 | The name is **Inktop**: "a lightweight desktop environment for jailbroken Kindles, with a vintage, analogue feel" |
| 2026-12-26 | Licence later. Build first, publish after |
| 2026-12-26 | Files is extensible: things done often in the terminal or over SSH can be added as actions |
| 2026-12-26 | Remote (on/off for SSH) and System join the first icons. While Remote is off, no laptop can connect or ask |
| 2026-12-26 | The clock is only the time and date on the home screen. No clock app, timer, stopwatch or Pomodoro |
| 2026-12-26 | The dashboard is part of the Kindle side, not of the task app: a lock-screen wallpaper with widgets from the Kindle, KOReader and the task app. The app syncs with Drive; the dashboard only asks the app |
| 2026-12-26 | SSH over Wi-Fi first, by key only and off by default. The cable is a backup, added later (decision card). This changes the order of "any laptop can connect by cable" above |
| 2026-12-26 | The approval popup has three choices: Allow once, Always allow, Deny |
| 2026-12-26 | The full environment has light and dark mode and follows the Kindle's own setting, with no separate switch |
| 2026-12-26 | Weather is part of the first home, next to the clock |
| 2026-12-26 | Order after Remote, suggested by the owner: replace Amazon's home with ours and the basics first, then add Files, browser, daily app and lock-screen dashboard one by one |
| 2026-12-26 | Home icons are four in a row, and the block is centred on the screen both ways |
| 2026-12-27 | After the first test: one browser instead of two, Commands inside System, a Gallery instead of the Wallpaper app, test scripts and the takeover item cleaned up, icons in an order that makes sense with a modern, uncluttered look and vintage feel |
| 2026-12-27 | Reader: try Verso, keep KOReader for now (decision card). If Verso does not suit, back to KOReader with ZenOS |
| 2026-12-27 | Closing an app always leads back to Inktop, without a switch. A tap on Kindle home is enough to reach Amazon's |
| 2026-12-27 | Home icons: the line drawings. Clock, weather and separate tiles stay as they are |
| 2026-12-27 | No Dark mode switch in Inktop: the one in Amazon's quick panel is enough |
| 2026-12-27 | Home: small square tiles on a grid, six across and as many rows as fit, moved by dragging. Replaces four in a row and the centred block. The owner approved the picture, with the start layout and the name Kindle |
| 2026-12-27 | Weather: no flash on a tap; the time of the update is hidden until tapped. After testing: always the small size, nothing grows |
| 2026-12-27 | The Settings icon is a gear, similar to Amazon's |
| 2026-12-27 | No box behind the clock and weather, also in dark mode |
| 2026-12-27 | Clock styles Bold (default), Dots, Dial and Classic, changed only in System with previews while choosing, the same clock on the home and the dashboard |
| 2026-12-27 | Dark mode: black tiles and pages. Its darkened wallpaper was replaced the same day, see the next line |
| 2026-12-27 | After testing: in dark mode the theme goes dark, and pictures and the wallpaper stay exactly as they are |
| 2026-12-27 | Gallery grouped by date, with delete and the other usual options |
| 2026-12-27 | Gallery: its icon is a hanging frame, its title never changes, messages stand below it, and Rotate has a preview before it saves a copy |
| 2026-12-27 | Daily: Python instead of Node for building, looking at and testing the phone app. The app itself stays JavaScript, because it runs in a browser |
| 2026-12-27 | Daily: the [design](../apps/daily/design/README.md) is approved and counts over any text about the look. Each page of the app is compared with it before it counts as done |
| 2026-12-27 | Daily, Notes: written straight on the page. One dot for each note, and the pencil only on the note in use, not on every line |
| 2026-12-28 | Daily, Notes: every dot the same, in the margin; the pencil takes its place on the note in use; three drag lines |
| 2026-12-27 | Daily: no switch to hide an event type on the lock screen. All types show there, as symbols without names |
| 2026-12-27 | Program and system folders are protected from changes in Inktop, because the release is for other people too. Details in [files.md](files.md#protected-places) |

## Set by the planning chat, the owner can change them
| Date | Choice |
| --- | --- |
| 2026-12-26 | Lua with GTK for Remote and the approval popup. Home and Files are decided after measuring |
| 2026-12-26 | KOReader is required for now. Changed on 2026-12-27: the first public release does not need it |
| 2026-12-26 | The window base is part of step 1 and holds only what Remote needs |
| 2026-12-26 | Remote has four screens: off, starting, on, problem. Closing the page leaves Remote on |
| 2026-12-26 | The look in [ui.md](ui.md): white page, black text, rounded outlines, no solid title bar |
| 2026-12-26 | Home: icon order, one small file per app, All apps and Wallpaper buttons only when they work, takeover until the next restart, "Kindle home" pauses it. Details in [home.md](home.md) |
| 2026-12-27 | Updates: no copying by hand. An update icon on the home when a new release exists; tap it, see what is new, tap Update, and Inktop loads itself again. Details in [release.md](release.md) |
| 2026-12-27 | First install by a command, the way KOReader was installed, not by copying files. Details in [release.md](release.md) |
| 2026-12-27 | Version 3 is the Daily app with the live lock screen; version 4 is the public release. See [plan.md](plan.md#versions) |
| 2026-12-27 | Whoever installs picks the reader and the parts, so nothing unused takes up room. |
| 2026-12-27 | Remote and Terminal are always installed. More readers can be added later. Licence, perhaps MIT, once the release is tested |
| 2026-12-27 | Daily: the same setup as the expense app, a frontend on GitHub Pages with the data in Google Drive, and a second Cloudflare Worker of its own in the same account and Google project |
| 2026-12-27 | One folder for books, `/mnt/us/books`, for every reader, so switching readers needs no copying |
| 2026-12-27 | Verso stays. In the first release, version 4, Amazon's reader is the default, and KOReader and Verso are choices. Inktop gets its own copies of KOReader's tools |
| 2026-12-27 | Three tracks side by side: version 3 (Daily), fixes from testing, which belong to no version, and version 4 on its own branch in its own folder. See [plan.md](plan.md#three-tracks) |
| 2026-12-28 | New icons, all 24: simple signs without shading or small details, chosen from drawn sheets. They replace the line drawings of 2026-12-27 |
| 2026-12-28 | Gallery: beside wallpapers and screenshots it shows the folder `pictures`, not books. One full refresh, which flashes once, on every change of screen |
| 2026-12-28 | Daily on the phone is tried on Android first, the owner's phone |
| 2026-12-28 | Folders: `kindle/` holds the system parts of Inktop, `apps/` the owner's own apps and games, each in its own folder: `apps/draw/`, `apps/daily/phone/`, `apps/daily/kindle/`. So an app stays together, and a new one needs no new installer code. See [draw.md](draw.md#building-it-all-in-one-go) |
| 2027-01-02 | The screens of Daily on the Kindle are approved. See [daily-kindle.md](daily-kindle.md) |
| 2027-01-02 | Daily on the Kindle uses only the 16 greys of the e-ink screen |
| 2027-01-02 | Daily on the Kindle has its own bar on top, and none at the bottom except on its home |
| 2027-01-02 | The two switches of a widget are called "Enable tile" and "Use on lock screen", on both sides. The second shows only while the tile is enabled |

## Proposed, waiting for the owner
- Terminal icon opens kTerm; Read opens KOReader.
- After the home takes over: Send to Kindle, saved commands, our terminal, then trying KOBrowser.
