# Overnight run, started 2026-12-26

Claude Code's own progress file. **Nothing here was tried on the Kindle.** "Passes" always means on the laptop, with stand-ins.
How to test in the morning: [morning-test.md](morning-test.md).

| Item | State |
| --- | --- |
| 1 Home page | Built, passes |
| 2 Opening apps | Built, passes |
| 3 Weather and System | Built, passes. The weather request was also made for real, from the laptop |
| 4 Takeover | Built, passes. Off after installing |
| 5 Install and uninstall | Built, passes |
| 6 Keyboard | Built, passes |
| 7 Files, wallpaper picker | Built, passes |
| 8 Browser | Built, passes. Also opened three real sites from the laptop |
| 9 Dashboard | Built, passes. The picture and its preview only |
| 10 Saved commands | Built, passes |

**A second run fixed faults in this and made pictures:** see "Fix run" in [build-log.md](build-log.md). Its test numbers replace the ones below.

## Tests
Full run after item 10, `tests/run-all.sh`, about 2 minutes, all with stand-ins on the laptop. 633 checks, none failed.

| Test | Checks passed |
| --- | --- |
| Remote, `test-connect.sh` and `test-remote-page.py` | 124 and 54 |
| Window base, `test-window.py` | 8 |
| Old takeover test, `test-takeover.py` | 30 |
| Install and uninstall, `test-install.sh` | 50, also with BusyBox's shell |
| Home, weather, System, takeover, `test-home.py` | 111 |
| Files, keyboard, wallpaper, `test-files.py` | 89 |
| Browser, `test-browser.py` | 92 |
| Dashboard, `test-dashboard.py` | 52 |
| Saved commands, `test-commands.py` | 23 |

The full set ran after items 5, 8 and 10, not after 6, 7 and 9: for those only their own tests ran. The runs after 5 and 8 each showed failures.
One was a real mistake in the window base; the others were tests that expected only the home's own tiles. All fixed since.

## How it is put together
- `kindle/inktop/ui/ui.lua` got free parts, pictures, long press and a kept copy of the page. Remote does not use the new things, and its tests
  still pass.
- `kindle/inktop/lib/`: shared by the home and later screens. `home/`, `system/`, `takeover/`, `files/`, `wallpaper/`, `browser/`,
  `dashboard/`, `saved/`: one folder a screen. `parts/`: which files belong to which install script.
- Every screen is a program of its own, started by `app.sh`, from its own copy in `/tmp`. A broken one cannot stop another.
- `tests/fake_kindle.py` is the stand-in Kindle; `tests/run-all.sh` runs everything side by side.

## Decisions
- **Takeover off: Kindle home ends the home completely.** Nothing of ours is left running. With the takeover on it only steps aside.
- **The page is kept by the X server as a ready picture.** Coming back is one copy to the screen, not a new drawing. Costs about
  1.4 MB, and as much again for the wallpaper.
- **The takeover jumps once**, when Amazon's home says it has opened, and looks once, 1.3 s later, whether it stayed. The test version looked every
  0.2 s. At most three jumps, then it gives up until the next app closes.
- **After KOReader** nothing is sent until Amazon's home has opened, as measured. The 3 to 9 s KOReader's own script takes stay.
- After a crash the home restarts out of sight, unless Amazon's home is in front: it must not jump over a book.
- The switch for the takeover is its own library item, **Inktop Takeover**, because System only reads.
- A wallpaper that is wider than the page is cut on both sides, so the page is always full. Taller ones are cut at the bottom, as planned.
- Clock and weather get a panel both or neither.
- At night "Clear" uses the sun picture: there are only seven weather pictures.
- Tapping the weather asks at most once a minute. A failed try counts for the hour; no Wi-Fi does not, and is looked at again after 10 minutes.
- An unknown line in an app file is a mistake: the tile is left out and the reason is in the log.
- The installer copies pictures from the laptop's `wallpapers/` folder and chooses Ridges, if it is there.

- Files: a picture is shown in its own program, so a broken one cannot end Files. Text files up to 1 MB. Nothing is ever overwritten.
- The browser is its own part with its own tile, **Web**. It opens only by a tap, and Amazon's keeps the tile **Browser**.
- The browser looks up a site's address by itself, refuses anything local, and tells `curl` to use exactly that address. So a site cannot point
  to the Kindle or the home network after the check.
- Pages and pictures are read by a separate program that first gives up root's rights and has limits for memory and time.
- There is no "main text only" view: long menus of a site come first, as on Wikipedia. An idea for later.
- Dashboard: finished and paused books do not count as "reading now". KOReader's files are read as text and never run. If one of them holds
  anything but plain values, the book is left out.
- The dashboard is redrawn only when its preview is opened or refreshed. The picture stays in `/tmp`.
- Saved commands use the same header lines as Files' actions, without `# For:`. A command runs with one tap unless it has `# Confirm: yes`.
- The order of the new tiles: Files, Web, Wallpaper, Commands. Eleven tiles fit on one page.

## Unproven, only the Kindle can tell
- Speed and look of all of it; how fast the wallpaper is prepared the first time.
- Whether the Kindle's X server keeps the ready pictures (`gdk_pixmap_new`), and whether its GTK opens JPEG, PNG and GIF.
- Whether its `curl` reaches Open-Meteo.
- Everything about the takeover in real use, above all KOReader.
- Speed of the browser and of Files with many files; how much memory a page with many pictures takes.
- Whether the Kindle's `curl` makes secure connections to today's sites, and whether its old kernel lets our programs give up root's rights. If
  not, the browser refuses to open pages instead of going on with all rights. That can also stop wallpapers from being prepared.
- Whether KOReader on this Kindle keeps its history and book notes where the dashboard looks. The format was written down from memory of
  KOReader's files, not checked against this Kindle.
- Taps on small keys of the keyboard with a real finger.
- Remote with the changed window base.

## Next
The owner tries [morning-test.md](morning-test.md). What fails there comes first. Not started: power-on, the dashboard on the lock screen, the
task app.

ALL DONE
