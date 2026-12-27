# Building version 2

From the owner's first test on the Kindle, 2026-12-27. Written by the planning chat. The design is in "Version 2" in [home.md](home.md) and
[browser.md](browser.md), "Gallery" in [files.md](files.md#gallery) and "Home icons" in [ui.md](ui.md#home-icons). Where they differ from older text, they count.

## Limits
- Build and test on the laptop. Ask the owner before copying anything to the Kindle.
- No commits or pushes. The owner does that.
- Nothing starts at power-on. An update keeps the owner's settings.
- Do not change how Remote behaves.
- Never weaken or skip a check to make it pass. A check for a removed feature may go, with a note.
- No names, addresses, home paths or downloaded pictures in the repo.
- In `docs/`, change only `build-log.md` and `morning-test.md`. List other corrections under "For the docs".

## Parts, in this order
Each part has its own tests before the next one starts. The fault described in part 2 comes first of all.
Every page follows "Page layouts for version 2" in [ui.md](ui.md#page-layouts-for-version-2). Remote stays as it is.

1. **Home:** nine small square tiles on a grid, six across, as in [home.md](home.md#version-2-from-the-owners-test-on-2026-12-27). The clock, date, weather, wallpaper, fonts and separate
   tiles stay as they are, except that the box behind the clock and weather goes, in light and dark mode. There is no shared panel.
   - Text colour without the box, the darkened wallpaper and the black tiles of dark mode: as in home.md. The display itself inverts in dark mode, so draw the
     opposite of what should be seen.
   - Switching the mode while the home is open redraws everything once, with a full refresh.
   - Test both modes and the switch, with Ridges, a black, a white and a busy picture, and with none. Look at pictures of it as the eye sees it.
   - [The grid](home.md#the-grid): first the fixed grid with its own tests, then moving tiles. The window base already knows a long press and a moving finger.
   - Test hold, drag, swap, cancel, tap and tap, save and reload, a damaged setting, a new and a removed app, a smaller screen, light and dark, the clock's
     minute, an app coming up or the drive being taken during a drag. Holding never opens an app.
   - Not provable on the laptop: how fast the outline follows the finger, and whether Amazon's own gestures get in the way. `morning-test.md` asks for both.
   - Weather: the time of the update shows only after a tap, a tap does not flash it, and the rest fills the space. Test both states with the longest words, in
     light and dark, weather that is 31 minutes, 4 hours and 13 hours old, and that new weather arriving keeps the state.
   - A new time repaints the wallpaper behind the old one and leaves no rectangle.
   - The drawings are in [design/icons](design/icons). They replace the old app icons; `koreader.svg` there is no longer used and may go. Check how each looks at its real size, normal, dark and tapped.
   - **Read** opens the reader named in `settings.conf`: `reader=koreader` or `reader=verso`. System has a row "Reader" to change it, shown only when
     both are installed. If the chosen one is missing, Read opens the other. The default is KOReader.
     The owner's own Kindle gets `reader=verso` when version 2 is installed there.
   - Start Verso with `/mnt/us/verso/verso.sh`. Like KOReader it pauses the window manager and opens Amazon's home at the end, so the same waiting rules
     count for both. See [device.md](device.md). Verso is never installed, updated or removed by Inktop.
2. **Always back to Inktop, and System:**
   - Closing any app leads back to Inktop, with no switch and no `takeover` setting. Only the Kindle home tile pauses it, until Inktop is
     tapped again.
   - Test it with an old settings file that says `takeover=off`, and with KOReader and Verso still ending.
   - `DESKTOP_OFF` is also checked before the restart after a crash. After two crashes in ten minutes the home gives up and leaves Amazon's.
   - **Fault seen on the Kindle, 2026-12-27, with the setting on:** after a tap on Inktop nothing was logged for 25 s. Then Amazon's home reported that it had
     opened, the log said "jump done after 24.76 s, 0 times", Amazon's home covered ours 1.2 s later, and ours did not come back. The time limit of a jump
     (`LASTS`) also counts the waiting before Amazon's home opens. The limit must start when it has opened. Being covered shortly after counts as not done.
     Find out why the page was silent so long, and test a late opening.
   - System gets the rows Commands, Dashboard, Reader, Clock, Weather place and Reset icon layout. The rest of today's page moves to About Inktop.
   - Clock: Bold, Dots, Dial and Classic, as in [home.md](home.md#version-2-from-the-owners-test-on-2026-12-27). One drawing module, `lib/clock.lua`, for the home, the dashboard
     and the page to choose. Test each in all three, in light and dark, at 00:00, 11:11, 12:00 and 23:59, with the longest date.
   - Classic uses the regular DM Serif Display font (77 kB) under the SIL Open Font License 1.1. Take the unchanged file and its `OFL.txt` from
     `ofl/dmserifdisplay` in the google/fonts repository, and ship both together. Load it for our programs only, from our own folder: install nothing in the
     Kindle's system. Check that the right font is really used, and list how that has to be proven on the Kindle.
   - No Dark mode row: Amazon's quick panel has the switch. The home only follows it.
   - Weather place: search by name, as in [home.md](home.md#version-2-from-the-owners-test-on-2026-12-27). Tests use a local stand-in.
   - Every way back still works. Then remove the library item Inktop Takeover.
3. **One browser:** the tile Browser opens the light one, and "Open in Amazon's browser" passes the address on.
4. **Gallery** in place of Wallpaper: grouped by date, full page, swipe, long press to select, and the menu in
   [files.md](files.md#gallery). Deleting asks first.
5. **Find wallpapers** in the Gallery. Tests use a local stand-in for the site, with at most 5 real requests to check the format. Search words
   must not be able to change the address or a command.
6. **Clean-up:**
   - Move Kindle Check, Remote Check, Window Test and `window-test.lua` out of `kindle/`, to a place that is never installed. Keep them usable.
   - Installing over the first version removes its old tiles and the takeover item.
   - Uninstalling also removes those, and our own check output (`inktop/check.txt`, `inktop/check-remote.txt`).
   - The owner's files, keys, links, wallpapers and settings stay. Uninstalling some parts leaves no dead icons.
7. **Dashboard:** the new layout, with the chosen clock and the weather. Still only a preview, not on the lock screen.
8. **Pictures** of every new or changed screen, 1072x1448, each in light and in dark as the eye sees it; the home also without a wallpaper. Look at each, and fix overlaps, cut text and
   anything off centre. Keep them outside the repo.
9. **All tests**, three times in a row.

## Done when
- `build-log.md` says what changed, the true test totals, and what is not proven on the Kindle. It lists the changed files and suggests a commit message.
- `morning-test.md` tests version 2 over an existing first version: backup first, safest parts first, and a way back for each step.
