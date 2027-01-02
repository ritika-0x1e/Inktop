# Build log

Written by Claude Code. Newest first. Say what was tested on the Kindle and what was not.

## For the docs
Corrections for the planning chat to make in the other docs. Remove a line once it is done.

- **Lock Test, 2027-01-02.** Built, on the laptop only.
  - daily-kindle.md: besides the fonts, four pictures of the design are copied to `inktop/state/lock-test/`, and Remove deletes them too. They come from `tests/kindle/lock-test/`, which the row in plan.md does not name. "Lock from the home" is a part of its own.
  - daily-kindle.md: way B switches Amazon's lock screen off for each part, not for the whole test.
- **Draw, and Date | Folder in the Gallery, 2026-12-28.** Built, on the laptop only. What the other docs do not say yet:
  - plan.md, README.md: Draw is built on the laptop. files.md: "To build: Date or Folder" is built. fixes.md: the open points for the Draw build are done.
  - draw.md: the page Open has Previous and Next when there are more drawings than fit. Questions (Delete, paper in the picture, leaving when nothing can be saved) stand in a box in the look of the others; the design has none.
    Drawing without a pause is saved after 5 seconds at the latest, not only a moment after lifting.
  - files.md: `lib/places.lua` also writes in `inktop/drawings/`, by `places.drawing`. The small pictures come from `lib/thumbs.lua`, which was `gallery/thumbs.lua`.
  - ui.md: `painter:grey`, `ui.house`, `ui.go_home`, `ui.finger`, `window:rename` and `on_lock`.
  - credits.md: Draw brings 14 more icons, all in `docs/design/icons`.
  - draw.md, "Flat, Round, Dry": see-through on paper and over pen lines, but over a fill, shading or Solid in a darker grey they cover it.
  - draw.md, "Icons": the tile on the home has its own icon, `draw`, a painter's palette with a brush, and no longer uses `draw-pen`. ui.md, "Home icons", can name it too.
- **Hotfix, the power button while Remote is on, 2026-12-28.** Built, on the laptop only.
  - connect.md: "The Kindle stays awake while Remote is on" now works through the idle timer, and locking turns Remote off. `preventScreenSaver` is not restored to its
    earlier value any more, it is always 0 afterwards.
  - fixes.md: "`preventScreenSaver` is never set to 1" has one exception, the fallback. And an older Remote's `sleep-before` is not put back, 0 is.
- **Fixes, round 4, 2026-12-28.** Built, on the laptop only. What the other docs do not say yet:
  - ui.md: the Home button, `window.no_home`, `window.unsaved`, `window:home_room()` and `ui.work`; that `kindle.change` is for what writes on the drive.
  - home.md: `home.sh back`.
- **Fixes, round 3, 2026-12-28.** Built, on the laptop only. What the other docs do not say yet:
  - fixes.md: the owner's additions of 2026-12-28 are not in it: a full refresh after every change of screen in the Gallery (this replaces the three cases of point 2 there; Files keeps them),
    point 5 (Rotate) and point 6 (the home's shadow).
  - ui.md: `window:change(build, whole)`, `lib/glass.lua`, and the rule that a pixmap is only copied with `gdk_draw_drawable`.
  - home.md: the full refresh when the home comes back, and when not.
  - credits.md: it names nine icons in `kindle/inktop/icons/`. That folder is gone; all 24 are in `docs/design/icons`.
- **Fixes, round 2, 2026-12-27.** Built, on the laptop only. What the other docs do not say yet:
  - files.md: the header line `# Writes: beside` or `inside` for actions, Show system files, the list `inktop/state/made-folders`, and the rules for protected places as built.
  - home.md: System has two pages of rows, with Screenshot in 5 seconds and Fast keys (off at first). Arrange icons is now Screen layout.
  - ui.md: the line for messages below the title, and `ui.full_refresh()`.
  - device.md: not proven yet are the touch device's name `goodix-ts` and the ways to a full refresh. See `FULL_REFRESH` in `device.conf`.
  - credits.md: the form of the full refresh request follows the public kernel header `mxcfb.h`, looked up in KOReader's and FBInk's copies of it. Only the names and numbers of the
    interface were used, no code.
- **Fixes, round 1, 2026-12-27.** Built, on the laptop only. What the other docs say differently, or do not say yet:
  - files.md: the Gallery no longer shows every picture on the drive, only its list of folders. It has a footer button **Menu**, and in Files the menu of a folder has Show in Gallery.
  - home.md: tiles can also be moved from System, **Arrange icons**.
  - fixes.md, 5: the reserved names (`documents`, `books`, `verso` and so on) count at every depth, so `pictures/books` is not shown either. If that is not wanted inside
    `pictures`, say so.
- **A page ends with its window, 2026-12-27.** ui.md: "To build: a page ends with its window" is built, on the laptop only, without the rule about 10 seconds hidden.
- **Remote's time limit, 2026-12-27.** connect.md: "To build: the time limit" is built, on the laptop only. The setting is called `remote_minutes`. The lock is now a
  link, `/tmp/inktop-remote.busy`, not a folder. ui.md: the row on Remote's page now says "Turns off at 14:35".
- **Version 2, 2026-12-27.** Built as version-2-plan.md says. What the other docs still say differently, or do not say:
  - plan.md, home.md, files.md, browser.md, dashboard.md, ui.md: version 2 is built on the laptop. files.md says "Not built yet" about the Gallery.
  - home.md: the lines about four tiles in a row, Web, Wallpaper, Commands as a tile and Inktop Takeover describe the first version.
  - README.md: "File manager with set as wallpaper" could name the Gallery. Kindle Check is now in `tests/kindle/`.
  - browser.md: the tile Browser belongs to the home. It opens ours when that is installed, otherwise Amazon's.
  - credits.md: the font is really in `kindle/inktop/fonts/` now, with its licence. New sources of data: place names by Open-Meteo's search, which come from GeoNames
    (CC BY 4.0); pictures found on Wallhaven, which belong to their makers. The icons for Web and Wallpaper are gone.
  - dashboard.md: a clock that says "at 10:26" on the lock screen is not built, because nothing goes to the lock screen yet.
  - CLAUDE.md: its example of a library item names Kindle Check, which is no longer installed.
  - overnight.md and the overnight list below describe the first version where they mention the takeover switch, the tile Web and the wallpaper picker.
- **Overnight run, 2026-12-27.** These parts are built, and say "not built" or "planned" in the docs: files.md, browser.md, dashboard.md, the
  keyboard in ui.md, the takeover in home.md, saved commands and Open-Meteo in credits.md. What differs from the docs:
  - home.md: the takeover is not simply on. It has its own switch, the library item **Inktop Takeover**, off after installing.
  - home.md and browser.md: our browser's tile is called **Web**; **Browser** stays Amazon's. The order after Kindle home is Files, Web,
    Wallpaper, Commands.
  - files.md: Details is part of Files itself, not an action. "Save from link" asks for a link; a second action does the same with
    the link inside a text file, so nothing has to be typed. Files has a Menu button for the folder that is shown. `documents`, Wallpapers
    and Actions cannot be renamed, moved or deleted there.
  - Saved commands are in `inktop/commands/`, ours in `inktop/commands/builtin/`. Same header lines as actions, without `# For:`.
  - home-plan.md: "Clear" at night uses the sun picture, because there is no moon among the seven weather pictures. If one is wanted, it has
    to be drawn.
  - dashboard.md: a book marked as finished or on hold in KOReader is not "reading now". The week starts on Monday; `week_starts=sunday` in
    `inktop/settings.conf` changes it.
- credits.md: icons made for Inktop in `kindle/inktop/icons/` (files, folder, file, file-text, file-image, file-archive, file-book, wallpaper, web,
  commands). No code was reused.
- connect.md and ui.md: the approval popup, the list of allowed laptops and the cable are built, see below. What differs from the docs:
  - The 6-digit code comes from both keys and a random number from each side, not from the laptop's key alone. A code from the key
    alone could be copied: a computer finds another key with the same 6 digits within seconds.
  - That code also covers the Kindle's own key, so nobody compares the long SHA256 code any more. The On screen no longer shows it, and
    the text size for long codes is gone from the style file.
  - "Allow once" really is one connection. `scp` after it asks again. It cannot forward ports.
  - `laptop/add-laptop.sh` is removed: a new laptop just runs `./laptop/connect.sh`. Asking uses `laptop/ask.sh` and port 2023.
  - If the popup breaks: kTerm on the Kindle does not turn approval off, it answers the one laptop that asks, with
    `sh /mnt/us/inktop/connect.sh answer once` (or `always`, `deny`).
  - The Off screen has a row "Connect over", Wi-Fi or USB cable. Both On and Off have a row "Allowed laptops". Rows with an arrow can be
    tapped. A popup takes no taps in its first second.
  - The laptop recognises a Kindle on the cable by the hardware address Amazon's driver gives it, not by USB id.
- connect.md, README.md and device.md: this Kindle's Wi-Fi only has 2.4 GHz (channels 1 to 13), and its Wi-Fi program offers no WPA3.
  So a phone hotspot has to be set to 2.4 GHz and WPA2. A 5 GHz hotspot is not listed at all.
- connect.md and device.md: the Kindle drops Wi-Fi by itself within a second of opening its drive to a computer.
- home.md, home-plan.md and device.md: the takeover test is done; the answers to their open questions are in the table below. The Browser
  icon should open a start page, not the bare app. Which page is the owner's choice; DuckDuckGo's light page for now.
- device.md: the network driver is started by `volumd` with `modprobe g_ether`. The firewall already lets everything in over `usb0`.

## 2027-01-02
### Lock Test, before the Kindle side of Daily
On the laptop only. **Not copied to the Kindle and not tried there.** Amazon's lock screen, `eips`, `powerd` and sleep were stand-ins, so nothing is known yet about the real lock screen.

- **Built:** `tests/kindle/Lock Test.sh`, one page with 9 parts, way B, Remove and Close. The next part is filled black, and a line says what to do. After a part it asks short questions; the answers go into the log. The next start knows what is done.
- **Pictures:** screens 01 and 21 of the design, made by `tests/kindle/lock-test/make-pictures.py` and reduced to 16 greys. The dark clock is screen 22, because 21 exists only on a light picture. The test itself writes only the number and time where "Last synced" stands, and the clock's time.
- **On the Kindle it needs** `documents/Lock Test.sh`, and in `inktop/state/lock-test/` the three `.ttf` of `apps/daily/kindle/fonts/` and the four `.png` of `tests/kindle/lock-test/`.
- **Way A** paints with Amazon's `eips -f -g`, 0, 1, 3 and 10 s after the lock event, each picture with its number. In dark mode the picture is handed over turned round.
- **Way B** opens only after the answers to Lock say that way A failed, and after a tap on "Run". Amazon's lock screen is off only from the start of a part until its end, not for the whole test.
- **Passcode:** no proven way to read it. The file `/var/local/system/userpasswdenabled` is known from forums only: if it is there, the test does not run. If not, the page asks, and only "No passcode" goes on. The log says whether the file was there.
- **Crash or hang:** the test's own script switches Amazon's lock screen on again, and if that is gone too, the watcher does. A hang is ended after 20 turns of 3 s without a sign of life, counted only while awake. If all three are killed, the next start does it first. Without way B nothing of Amazon's is touched.
- **Found while testing:** making a picture took 0.7 s on the laptop, which could have looked like a hang on the Kindle. Cairo and zlib do it now, in about 12 ms. The log notes the times on the Kindle.
- **Tests:** `tests/test-lock.py` 200 checks, `tests/test-install.sh` 91, all passed. Not covered: real sleep, and running out of battery.

**Commit message:** `Lock Test: can our own picture stay on the lock screen; fonts for Daily on the Kindle`

### Fix round 5: Draw's sheet, Gallery rows, Crop, Remote waits for the Wi-Fi
On the laptop only. **Not tried on the Kindle.** Home and Draw are version 0.4; update the home first, Draw asks for it.

- **Draw, the sheet:** a new drawing is as wide as the window and as high as the window without Draw's bar. An empty one follows the window, the first stroke fixes its size, and the file keeps it. Older drawings, 1072 x 1448, open as they were;
  Move reaches their top, also in Full canvas. Full canvas hides only the bar: the sheet stays, with plain grey where the bar was.
- **Gallery:** 3 rows on every page but the last, in Date and in Folder. The height of a small picture is calculated once for all pages and is part of its key, so the first look makes new small pictures.
- **Crop,** in Draw (More) and in the Gallery (below Rotate). Shared: `lib/frame.lua`, the frame, and `lib/cut.lua`, the cutting. In Draw it is a step of its own in the file and takes nothing away. The Gallery always makes a copy beside the original.
- **Remote** waits up to 3 minutes for a lost Wi-Fi and goes on only on the same network. Its page says so.
- **The two Undo checks of Box and Oval were right: the fault was in Draw.** While a shape is dragged, its outline is drawn and taken away again. `sheet.lua` marked too few squares along a line, so now and then pixels stayed in the drawing,
  and Undo did not know them. Of 300 random drags 214 left some; now none do. The guess below, that the test looks too early, was wrong.
  The checks that read a trace too early in the same test now wait.
- **Tests,** one file at a time. All passed: Draw 388 checks, with the part `shapes` 12 times out of 12; Gallery 232; Crop 35, with all 8 camera orientations, broken and too large pictures; Remote 221 in 22 parts, its page 67 and 14; home 505, Files 176,
  Browser 104, dark mode 291, Home button 370, Dashboard 63, window 8, places 219, Commands 23, Draw Test 56, pages 46. Old drawings, a full drive and a crash are in Draw's part `cropold`.
- **Only the Kindle can show:** whether the frame follows a finger well, how long Crop takes on a large photo, whether the sheet really fits below Amazon's status bar, and whether Wi-Fi comes back with the same address after a real loss.

**Commit message:** `Draw: sheet as large as the window; Crop in Draw and Gallery; 3 rows in the Gallery; Remote waits for the Wi-Fi; version 0.4`

### Draw: Undo is quick again after large areas
On the laptop only. **Not tried on the Kindle.** The lighter marker on dark areas is as it was.

- **Cause:** since the marker work a kept Undo picture had three parts instead of one. Of 25 steps over the whole sheet only 5 fitted in the 24 MB, before it 16. For every older step, all strokes were drawn again.
- **Now:** a large picture is kept packed, exactly. `area` is stored by how it differs from the picture, `tint` by how it follows from `area`, so the two take almost no room. Small pictures stay plain. The limit is still 24 MB.
  When a picture is gone all the same, the strokes are drawn again once, and the steps before it get their pictures back on the way. Redo without a picture draws only its own stroke.
- **Measured,** 25 steps each, without the window. Time is for all 25 steps back:

| | Last commit | With the marker work | Now |
| --- | --- | --- | --- |
| Fills: size of a picture, how many are kept | 1516 KB, 16 | 4548 KB, 5 | 88 KB, 25 |
| Fills: strokes drawn again, time | 225, 0.35 to 0.54 s | 610, 3.7 s | 0, 0.29 to 0.39 s |
| Large shadings: size, kept | 1451 KB, 16 | 4354 KB, 5 | 1044 KB, 23 |
| Large shadings: drawn again, time | 225, 1.9 to 2.6 s | 610, 12.2 s | 22, 1.1 to 1.4 s |
| Pen strokes: size, drawn again, time | 28 KB, 0, 3 to 5 ms | 28 KB, 0, 2 ms | 28 KB, 0, 2 ms |
| Strokes on a filled sheet: size, drawn again, time | 90 KB, 0, 8 to 13 ms | 269 KB, 0, 20 ms | 269 KB, 0, 5 to 7 ms |
| Memory with 500 strokes, and zoomed in | 33 MB, 50 MB | 43 MB, 78 MB | 43 MB, 78 MB |

- **Not better:** drawing a very large shading takes about twice as long as on the last commit, mostly the marker work and now also the packing. With 40 such shadings the measuring program, without the window, used 91 MB at most. It was 74 on the last commit and 83 with the marker work.
- **The test "25 steps back"** looked at the sheet before Draw had caught up. Now it waits until Draw has written the 25 steps to its file. It compares the same as before.
  New: a check that counts the strokes that Undo and Redo draw again, and compares every picture exactly. It fails without the fix.
- **Tests:** all of Draw's test five times, 300 ok each time. The full run, once: 2772 checks passed and 5 failed.
  - 2 in Draw: "one Undo takes it away" for Box and Oval with Shade. The part `shapes` passed in every other run that day that came to its end, and Undo and Redo of 126 shapes, compared byte by byte, were all exact.
    The likely reason is that the test looks too early on a busy laptop (`sheet()` in the test), as on 2026-12-28. Not proven, and not changed.
  - 3 in parts that were not touched: 2 in `test-connect.sh` (`limit`, `end`), 1 in `test-home.py` (`slow8`). All three passed when repeated. They measure seconds.

**Commit message:** `Draw: a lighter marker shows on dark areas, Undo stays quick, and its own icon`

## 2026-12-29
### Draw: a lighter marker shows on dark areas
Seen by the owner on the Kindle: after Fill, a marker did not show, and then the same over dark shading. Fixed and tested on the laptop. Not tried on the Kindle yet.

- **Cause:** Flat, Round and Dry only darkened what was below, as on paper. A white one changed nothing, and one lighter than the area came out darker than the area.
- **Now:** over anything drawn with a darker grey than the marker's (Fill, a shape with Inside Filled, every shading, Solid) it covers with the picked grey. Pen lines on it stay visible. That place is then like
  paper: the next crossing is darker, evenly, without the pattern of the shading. On paper, over pen lines, and over areas in the same or a lighter grey, nothing changed.
- **How:** a layer has two more pictures, `area` and `tint`, once there is such an area. They are copied, undone and zoomed with it.
- **Cost, on the laptop:** drawing again takes as long as before. Memory with 500 strokes is 43 MB, zoomed in 78 MB. It was 33 and 50.
- **Pen and Shade** did show on a fill in the test, before too. Shade starts at 50 % opacity, so black on a dark grey is only a little darker.
- Tests: parts `over` and `covers` in `tests/test-draw-app.py`, which fail without the fix. All of Draw's test, run again on 2027-01-02: 295 ok and 1 failed, "25 steps back". Solved since, see above. Install: 91 ok.

## 2026-12-28
### Draw's own icon, and 0.3 on the Kindle
- **The tile Draw shows a painter's palette with a brush,** `docs/design/icons/draw.svg`, drawn for Inktop. The pencil `draw-pen` stays on Draw's bar. `lib/icons.lua` does not know the path steps S and T, so new icons use C.
- **On the Kindle:** version 0.3 with Draw was copied over Wi-Fi, and after a restart its home started without an error in its log. Draw was opened there; what works in it is not checked yet. Draw Test was removed.

### Draw: fixes before it goes on the Kindle
On the laptop only. **Nothing here was on the Kindle.**

- **Leaving when the strokes cannot be saved:** the house and Close ask "Not saved", with Try again, Stay and Leave anyway. Before, those strokes were lost without a word. When the Kindle itself ends Draw, nobody can be asked: then it only tries to save.
- **Move at 100 %, then Full canvas:** the sheet goes back inside its limits. `sheet.lua` reads nothing outside the picture, wherever the sheet stands.
- **Version 0.3.** `install-app.sh` refuses a home with another number and names `install-home.sh`. Before, the number was still 0.2, so an old home was taken for the right one.
- **A Save that failed** says "Not saved" until a Save works, or another drawing is opened. That holds also when only the strokes are saved later by themselves.
- **Touch:** the parts of a choice row take a touch over 68 px instead of 58. They look the same. A tap on the bar takes a passing message away.
- **The home test that failed now and then: the test was at fault,** in two places. The home refreshes once and at the right time.
  - "moving again at once": the refresh comes 0.6 s after the last drawing, and the test's finger came after 0.6 s as well. When the finger was first, the home rightly waited until that move had ended.
    Now the test waits for the refresh itself. The other order, the finger first, has a check of its own: no refresh during the move, one after it.
  - "and only once": when a new minute began just after the refresh, the clock was drawn, and the test wanted no drawing at all after it. In the runs looked at, that was at 17:44:00. Now the test's clock stands still.

**Tests:** new parts `leaving` and `canvas` in `tests/test-draw-app.py`, and a check of the version in `tests/test-install.sh`. Each was seen to fail without its fix. Part `refresh` of `tests/test-home.py` passed 12 times of 12.
The full run, once, four at a time: 2733 checks passed and 12 failed. No code of the Kindle was changed after it, only `tests/test-draw-app.py`.
- **1 came from this work:** "it starts with an empty Undo" compared pictures with the message in them, and a tap on the bar now takes that message away. The check leaves it out now.
- **11 passed when repeated:** 6 of Draw (Undo, Shapes with Shade, zoom), 2 in `test-draw.py`, "Next leads to Loading" twice in `test-home-button.py`, and "with a name that the Gallery shows" in `test-home.py`.
  Another program kept the laptop busy, which is the likely reason. It is not proven: Draw's tests also passed twice side by side. Draw's test now waits as long as Draw still has something to do.
- After that, all of `tests/test-draw-app.py` passed three times, 268 checks each.

**Commit message:** `Draw: ask before strokes are lost, and fixes before the first try on the Kindle; version 0.3`

### Draw, the Gallery by folder, and three small points
Built from draw.md, files.md and "Open points for the Draw build" in fixes.md, on the laptop only. **Nothing here was on the Kindle.**

- **Draw** is in `apps/draw/`. On the Kindle: `inktop/draw/`, the tile `inktop/apps/draw.app`, the list `inktop/parts/draw.txt`. Drawings, their settings and Recent are in `inktop/drawings/`, saved pictures in `pictures/Drawings`.
- **Tools:** Pen, Marker, Shade, Shapes, Fill, two erasers, 16 greys, Recent, Undo and Redo, zoom with Move, paper, mirror, Trace, Full canvas, Save, Clear, New, Open, Copy.
- **A drawing is a list of strokes** that only grows. A line that was cut off by a crash is skipped, and the rest opens.
- **The sheet** is plain grey bytes. Only the changed rectangle is copied to the window, turned round first in dark mode.
- **Zoom** shows an enlarged picture at once and draws the strokes sharp afterwards, in short pieces. One can draw meanwhile.
- **The tile** starts at row 4, place 4. When another app is there, it takes the first free cell. No other tile moves.
- **Installing:** `laptop/install-app.sh draw <drive>` and `uninstall-app.sh`, for every folder in `apps/` with a `parts.txt`. The home must be there first. Installing the home also updates installed apps.
  An app with the name of a system part is refused. Uninstalling keeps drawings and pictures.
- **Gallery:** Date | Folder. In Folder, the group with the newest picture comes first, and a picture in two folders is in both groups. In Date it is there once, as before. The choice is `gallery_view` in `settings.conf`.
- **Small points:** `lipc-get-prop -s` in `connect.sh`, "Draw Test" in the list of old items, the comment on `TOUCH_DEVICE`.

**Found on the way:** each new stroke put off saving, so someone who drew without a pause was never saved. Now 5 seconds is the longest, plus the stroke under the finger.

**Tests:** new `tests/test-draw-app.py`; new parts for the Gallery's switch, Draw's tile and the installer. The sheet, greys and samples are compared pixel by pixel in light and dark.
A sheet that is moved while zoomed is drawn again and may differ by 1 of 255 greys from before.
`tests/run-all.sh` now runs five tests at a time, and `test-pages.py` by itself at the end. With all at once, the laptop was too busy and good tests failed.
The last full run, four at a time: 2702 checks passed and 2 failed.
- `test-home.py`, part `refresh`, "moving again at once": it failed now and then, also before this work: 4 of 12 runs on the last commit, 5 of 12 then. Solved since, see above.
- `test-pages.py`, "a covered page uses no processor time", for Remote: 0.34 ms where 0.3 is allowed. Repeated three times by itself, every page used none, as on the last commit.

**500 strokes, on the laptop:** file 358 KB; memory 21 to 22 MB with an empty sheet, 33 MB with the strokes, 47 MB zoomed in; opening about 1.8 s; Whole line 0.07 s, its Undo 0.02 s; sharp at 200 % after about 2.6 s.
The Kindle is much slower, so these times say little about it.

**Only the Kindle can show**
- How a line feels under the finger, how much the screen flashes, and whether fast lines have gaps.
- Time and memory with a full drawing, for opening, zoom and Fill above all.
- Full canvas: whether Amazon's status bar really goes and comes back, and whether the edges take touches.
- What stays behind as a shadow after Clear, zoom and closing a box, and whether the full refresh there is right.
- Dark mode as the eye sees it: the sheet white, the greys true.
- Locking while drawing, and a computer taking the drive while drawing.
- The words in the Kindle's own font: the laptop has another one, so widths differ a little.

**Commit message:** `Draw: the whole app, with its installer; Gallery by date or folder; three small points`

### Hotfix: the power button locks while Remote is on
Seen on the Kindle: with Remote on, a short press did nothing, because Remote set `preventScreenSaver` to 1. Changed on the laptop only. **Nothing here was on the Kindle.**

- **Staying awake:** the monitor writes `touchScreenSaverTimeout=1` to `com.lab126.powerd` about once a minute, never while the Kindle is locked. If the monitor dies, the Kindle sleeps as normal.
- **Locking** turns Remote off, with "The Kindle was locked." on its page and in `connect.log`. The monitor asks for powerd's `state` every second between its rounds.
- **If the timer cannot be written,** at the start or later, `preventScreenSaver` is used as before, and Remote's page says "The power button does not lock the Kindle while Remote is on."
- **`preventScreenSaver` is 0 however Remote ends,** also if it was 1 before. After an update, the new version makes the old one, still on or crashed, leave 0 as well.
  If both background parts are killed while the fallback is in use, it stays 1 until Remote's page is opened, or a restart.

**Tests:** new parts `awake`, `press`, `refused`, `ends` and `old` in `tests/test-connect.sh`. The 40 minutes are 40 seconds there, with every other time shortened alike. `old` runs the real
version from before this fix. All of Remote's tests passed; the full suite was not run.

**Only the Kindle can show**
- That writing the timer really keeps it awake: Remote on, untouched for 15 minutes, still awake and reachable. If the write is accepted but does nothing, the Kindle locks by itself, and
  Remote then says "The Kindle was locked."
- That powerd's `state` says `screenSaver` when locked. This word has not been checked on this Kindle.
- A press with Remote on locks it, and after unlocking Remote is off, with the reason. Also a press right after another: a lock shorter than about a second can be missed, and Remote then stays on.

**Commit message:** `Hotfix: the power button locks the Kindle while Remote is on, and turns Remote off`

### Fixes, round 4: the Home button
Built from fixes.md, "Round 4", on the laptop only. **Nothing here was on the Kindle.**

- **Once, in `ui.lua`.** It adds the house to every page by itself, at the same place: tap area 100 x 90 px, drawing 64 px, right edge at the margin. The drawing is `kindle-home.svg`, unchanged.
  Not on the home, not in popups, and not when the home is not installed (Remote alone).
- **One tap** ends the program, and also the pages of ours below it: the dashboard and Commands lie over System. Then `home.sh back` tells the home. Usually it shows by itself, as after Close.
  When something else lies between, it comes to the front. From a page opened in the library it is the same as tapping Inktop there. If the home does not run, it opens.
- **Room:** titles are cut before the button. "No wallpaper", the Menu button in Files and the Browser's menu moved left of it.
- **On a picture** it stands on a small patch in the page's colour. Today a picture never shows without its buttons; if that comes, the house goes with them.
- **It asks** "Leave this page?" with Stay and Leave when the text differs from what stood there first. Also for words typed on the Browser's first page.
- **Away** from the start of a copy, move, rename, delete, zip, new folder, saved copy or Set as wallpaper until its end, also in the first 0.4 s when no Stop shows yet, and while a saved command
  runs. It stays while something is only searched or loaded. Remote's "Starting..." and "Turning off..." have no buttons, so no house either.
- **Tidying up:** Close left working files in `/tmp`, such as opened pictures. Now Close and Home both stop what still makes one and remove them. What stays, as before: the copy of the program,
  its log, the Gallery's list, and what was copied for Paste.

**Tests:** new `tests/test-home-button.py`, every page of every program in both modes: place, look, nothing touching it, one tap from the deepest page, one full refresh, nothing left behind, the question,
and away while busy, with slowed-down commands.
In the one full run 5 of 16 test files passed. The laptop was busy with other work, and most failures were pages that opened too late. Two were real, both in the tests: `test-dark.py` did not
expect the house on a picture's page, and `test-remote-page.py` had no icons. Both are changed. Every part that had failed was then run again by itself, and passed. There was no second full run.

**To look at on the Kindle, only it can show these**
- Whether the finger hits it easily, so close to the status bar, without opening Amazon's quick panel.
- That the home really shows after one tap with one flash, from each program, and how long it takes. Also from Remote opened in the library, with Amazon's home in front before.
- Whether the question comes up in the middle, and holds back taps on the page below.
- The house on a light and a dark picture, and in dark mode.

**Commit message:** `Fixes, round 4: a Home button on every page`

### Fixes, round 3
Built from fixes.md, "Round 3", points 1 to 4, and the owner's points 5 and 6 and new rule for the shadow, on the laptop only. **Nothing here was on the Kindle.**

**1. Dark mode**
- The pretended display now does what was measured: `kindle_screen.look()` turns round the whole screen memory, and `ui-trace.lua` turns round every cairo copy of a pixmap of 62 x 62 or more.
  With the code of round 2 the new `tests/test-dark.py` failed as the owner saw it: on a dark wallpaper a negative, white tiles and a black clock; opened pictures negative.
  One difference: here the Gallery's list was a negative too, and on the Kindle it looked right. That is still not explained.
- Both cairo copies are now `gdk_draw_drawable`, cut to the area that is drawn and to the item. `DISPLAY_INVERTS_PICTURES=yes`.
- Handing over a picture the other way round: 33 ms for a whole page on the laptop, 193 ms before. A switch of the mode, from the event to the home drawn with a wallpaper: about 65 to 105 ms on the laptop, 30 to 75 ms with the old (wrong) code. Not measured on the Kindle.
- Clock and weather in dark mode: white, with the black edge on a mixed picture, and black only when fewer than 4 % behind them are dark.

**2. Opened pictures, and the shadow in the Gallery**
- New: `lib/glass.lua`, for the Gallery and Files. Another screen is drawn whole. The Gallery then asks for one full refresh for every change of screen, 1 s after the last drawing, and not
  while something loads. One second, because a page takes no taps in its first half second: with less, quick taps would each flash.
- Small pictures still on their way to the page hold it back, so the list flashes once, when it is complete.
- Opening the Gallery itself does not flash: it was not in the owner's list. Selecting pictures does not either.
- Files keeps the rule of fixes.md: after Previous or Next, and when the list is back.

**3. `tests/pictures.py`** runs through every page in both modes, and ends with an error when a page does not come. New: Files with every kind of file, the locks, a tapped tile, all seven kinds of weather.

**4. Icons**
- The nine older drawings in `kindle/inktop/icons` are gone. The installer takes all 24 from `docs/design/icons`, unchanged. `test-install.sh` compares them byte for byte, for a first install and an update.
- No other icon was found. Ticks and the check marks are drawn in the code and stay.

**5. Rotate**
- Cause of the white background: the same cairo copy as in point 1. In dark mode the old code showed the page around the picture white and the picture as a negative, in all four positions.
- Not found on the laptop: a bar or an old position that stays. In light mode the old code left nothing behind in the screen memory. So what stayed there was most likely only on the glass.
- Now one part covers everything between the title and the bottom bar: the page's colour first, then the picture. The page after Cancel and Save copy is drawn whole. One full refresh for each turn and one after leaving.

**6. The shadow of Amazon's home**
- `front.lua` tells the home when it is in front to stay, and the home then asks for one full refresh after its last drawing. The same function as for moving tiles, so never two for one return.
- When an app closes and Amazon's home does not open, nothing used to say "to stay". Now 1.3 s in front without anything else coming counts as that.
- None after unlocking: the lock picture has cleaned the glass. If the Kindle is locked while the home is just coming back, there is none either.
- If Amazon's home covers the page again after the flash, that is a new return, and it flashes again.

**Tests:** laptop only, nothing on the Kindle. In the last full run 13 of 15 test files passed, `test-dark.py` (291 checks) among them. The other two:
- `test-gallery.py`, part `work`: the first tap on a photo was lost, in two of three full runs. Alone, and in 6 more runs on a busy laptop, it passed. Why the tap is lost is not found.
- `test-pages.py`, parts `time1` and `time2` (a covered page uses less than 0.3 ms in 3 s): failed in all three full runs, passed alone afterwards. Under load `time1` also failed with the old code.

**To look at on the Kindle, only it can show these**
- Dark and light: home with a dark, a mixed, a very light and no wallpaper; Gallery list, opened picture, Rotate, Find wallpapers, Files, Browser, clock previews, dashboard preview; switching with each open.
- That the shadows and bars are really gone: whether `FULL_REFRESH=driver` works at all has not been seen yet for these pages.
- Whether one flash for every screen of the Gallery is pleasant, and whether 1 s after the drawing is right.
- The home: from the library, back from Amazon's home, an app, Verso and KOReader. One flash each. None after unlocking or closing a popup.
- The new icons, and how long a switch of the mode takes.

**Commit message:** `Fixes, round 3: dark mode as measured, no shadows in the Gallery, Rotate and the home, new icons`

## 2026-12-27
### Fixes, round 2
Built from fixes.md, "Round 2", all eleven items, on the laptop only. **Nothing here was on the Kindle.**

**1. Dark mode**
- Pictures are never turned round or darkened. No `.inv` files any more. Clock and weather first decide what the eye should see on the picture, white or black, then which role that is.
- `device.conf` has `DISPLAY_INVERTS_PICTURES=no`. Only `ui.lua` reads it.
- The tests now turn the drawing colours round and leave pictures alone, as the Kindle does. Before, they could not have seen this fault.
- For the owner: `tests/kindle/Dark Mode Test.sh`, one file for `documents/`.

**2. Protected places**
- `lib/places.lua` has the rules and the one function that moves, copies, renames, deletes, makes folders and saves pictures. It asks again at that moment, for both ends. Files, Gallery,
  Browser, Find wallpapers and Save from link use it.
- Folders made with New at the top are kept in `inktop/state/made-folders`, each with a checksum. A damaged line counts as none.
- A program's name, such as `kterm` or `fonts`, is refused for a new folder at the top.
- Zip, Unzip and Save from link have a new header line, `# Writes: beside` or `inside`, and check again when they run. In `documents` a zip with a script in it is not unpacked.
- A folder in `documents` that holds a script, or reading data without its book, cannot be moved or deleted as a whole.
- If two books share one `.sdr` folder, it stays when one is deleted, and is copied when one is moved.
- The Gallery offers only Copy and Details, and Set as wallpaper, for a picture in a protected folder.

**3. Typing**
- The log is off unless `INKTOP_TYPING_LOG` is set. `INKTOP_TYPING_STEP=0` to `5` takes the later steps away again. `tests/measure-typing.py` compares them.
- Measured on the laptop, one letter at a time. Times differ by about 1 ms from run to run, so only the large differences mean something:

| Step | Letter drawn after | Area drawn for each letter |
|---|---|---|
| 0, as it was | 2.6 ms | 264,000 px |
| 1, only the text line | 3.3 ms | 264,000 px |
| 2, only the new letter | 2.4 ms | 152,000 px |
| 3, a small mark on the key | 1.2 ms | 6,700 px |
| 4, fast letters together | 1.2 ms | 6,700 px; 4,200 px when typed fast |
| 5, no waiting | 0.9 ms | 6,700 px; 4,200 px when typed fast |

- The area is the rectangle around everything drawn at once. Step 3 gains most here. Steps 1 and 5 save work that the laptop is too fast to show.
- With step 4 a letter can come up to 80 ms later while typing fast. The first one after a pause comes at once.
- **Fast keys**, reading the touch screen itself, is a row of its own in System and is **off** at first, because it is not proven on the Kindle. It is only believed after a press came both
  ways at the same place, and closes itself if the places do not fit. The name of the touch device in `device.conf`, `goodix-ts`, is a guess. If it is wrong, Fast keys does nothing.
- No quicker refresh mode was looked for.
- For the owner: `tests/kindle/Typing Test.sh` has each step and Fast keys to try, and lists the names of the input devices.

**4. Messages** stand on a small line below the title in every page (`lib/message.lua`), and go at the next tap or after 4 s. All titles stand about 13 px higher for that.
A command that failed or was stopped says so on that line as well.

**5. Rotate** shows the picture with Turn left, Turn right, Cancel and Save copy. A picture of more than 12.6 million pixels is refused at once.

**6. Screenshot in 5 seconds** is in System, which has two pages of rows now. The touch of two corners is not built: it waits for the Kindle test, as fixes.md says.

**7. The weather** has one size. **8. The Gallery's icon:** there is only the one drawing, right in tile and title, light, dark and tapped.

**9. The clock** starts 24 px below the status bar in all four styles, measured from the drawn digits. Dial moved down, the other three moved up by up to 8 px, because they were further away already.
Date and weather go along. Done is 50 px high, was 58, and stands 14 px lower. The grid did not move. The same on the dashboard and in the clock's previews.

**10. Names:** Screen layout and Reset screen layout.

**11. One full refresh after moving tiles**
- `ui.full_refresh()` asks for it. `home.lua` calls it 0.6 s after the last drawing, once, for every way moving can end. Never while tiles move, and not over an app: then it waits until the
  home is in front again. After a lock there is none, because the lock picture has cleaned the glass already.
- `FULL_REFRESH` in `device.conf` names the way: `driver` (the choice now), `driver-turned`, `eips` or `no`. If it fails, only a line in the log says so.
- **No way is confirmed.** The laptop has no e-ink screen, so only the asking was tested, not the effect.
  - `driver` sends the screen driver one update of the whole screen, "full", in 16 greys. The form of the request comes from the public header `mxcfb.h` for this board. Another driver
    would refuse it, and nothing would happen.
  - In dark mode `driver` could show the page the wrong way round until the next drawing. Then `driver-turned` should be right.
  - `eips` is Amazon's own program, asked to print an empty text with a full update (`eips -f ''`). That comes from forum posts, not from Amazon.
  - No setting of Amazon's window manager that does this was found.
- For the owner: `tests/kindle/Full Refresh Test.sh` leaves a trace of a grid and has a button for each way. Try it in light and in dark mode.

**Uninstalling** also removes the three new test pages, and with the settings the list of folders made at the top. The folders themselves stay.

**Tested on the laptop**
- New: `test-places.py` (219 checks: every kind of change, both ends, with kterm, verso, extensions, audible, System Volume Information, inktop and an unknown folder; other spellings, links,
  damaged and missing lists); `test-files.py` protected, typing, touch, kindle; `test-gallery.py` rotate, message; `test-home.py` screenshot, icon, refresh; two more checks in `test-install.sh`.
- Full run on the finished code: 12 of 14 test files passed. `test-gallery.py` stopped in its part "work", where a page came too late for the test, and `test-pages.py` had 3 failures
  (a covered page's processor time, twice, and Remote's connection after its window was destroyed). Run again with only those two side by side, both passed completely: 178 and 46 checks.
  An earlier full run had other failures there, so it is most likely the load of all tests at once, but that is not proven.
- That earlier run also found two tests that no longer fitted: one looked for a message in its old place, one counted on five of today's pictures, and late in the evening only four are there.

**Only the Kindle can show**
- Full refresh: whether the trace of the grid is gone, which way does it, whether it flashes only once, and whether dark mode stays dark.
- Dark mode: whether wallpaper, clock and weather look right, and what the fourth picture of the Dark Mode Test does.
- Typing: whether it feels faster, how late a press reaches us, and whether two thumbs lose letters. The laptop says little about either.
- Fast keys: the device's name, whether its places fit the screen, and whether a letter ever counts twice.
- Screenshots over the home, Verso, kTerm and Amazon's home, and whether the locked Kindle is recognised.
- Whether moving a book with its `.sdr` keeps the reading position in Amazon's reader, KOReader and Verso.
- Renaming only capital letters on the real drive, which takes `Books` and `books` for one name. The laptop's drive does not.
- Whether the gap above the clock looks right with the Kindle's own font.
- How long turning a large photo takes.

**Changed files:** everything uncommitted in `kindle/`, `laptop/` and `tests/`, and `docs/build-log.md`.

**Commit message:** `Fixes, round 2: dark mode keeps pictures, protected places, faster typing, messages, rotate, screenshots, one clock gap, full refresh after moving tiles`

### Fixes, round 1
Built from fixes.md, all five, on the laptop only. **Nothing here was on the Kindle.**

**1. Press and hold**
- Only button 1 is a finger now, for the press and the release. Button 9, which the Kindle sends after 0.5 s, and every other number change nothing.
- A finger that moves too far lets go of what it holds: no long press, and no tap when it lifts.
- System has **Arrange icons** above Reset icon layout. It closes System and shows the home with the outlines and Done. Without the home it says "Open Inktop first".

**2. GTK warnings at the start**
- Before the page is made, a wish to come to the front is only remembered, and counts once when the page is there. The same for a second tap on Inktop in that time.

**3. Remote's page**
- Measured on the laptop: nearly all the work was in the programs that asked for the Wi-Fi's name, every 6 s, also while Remote was on and the answer was not used.
- Now each second it only reads a few small files. It asks for the name only on the Off screen: at the start, when `/proc/net/route` changes, 5 s after that, and once a minute.
- With nothing changing, 30 s cost 10 to 40 ms of processor time, before 60 to 120 ms. The old page asked for the name 6 times in that time, the new one not at all.

**4. Flashing when Verso closes**
- After a request to come to the front, the home waits until the window manager has shown the page. It asks again only when that has happened and the page is covered, or after 6 s
  without an answer.
- No second full drawing 3 s after a reader, if the whole page reached the glass after the reader's script had ended. A drawing before that end does not count: then it draws again.
- What the page missed while a reader ran is no longer drawn a second time either.
- The home's log now has each request ("to the front"), its answer ("shown, 0.11 s after it was asked for", "no answer for 6.6 s") and each full drawing with its reason.
- Still two full drawings when Amazon's home opens more than 3 s after the reader ended: the page draws at 3 s, and once more when it comes back over Amazon's home.
- If the window manager needs longer than 6 s, the second request is still carried out afterwards, so there is one more flash.

**5. The Gallery**
- It shows `inktop/wallpapers`, `pictures` and `screenshot*.png` in the top folder, and the folders in `gallery_folders`, written as `gallery_folders=Trip|Photos/2025`.
- Files: Show in Gallery and Remove from Gallery in the menu of a folder. Gallery: **Menu** lists the added folders, also those that are gone, with Remove.
- An old version of Inktop is known by its name (`inktop-version-1`, `inktop.old`, `inktop2`) or by having `connect.sh` and `ui` inside.
- The same picture twice is shown once, by size and then MD5. Of several in Wallpapers, the one that is the wallpaper is shown. Checksums are kept in `/tmp`, so each is worked out once.
- Delete says that there are more copies and which folder this one is in. Afterwards the other copy shows.
- New: moving or copying to a folder that the Gallery does not show says so.
- Pictures from the browser and Find wallpapers already went to `pictures` or Wallpapers. Nothing changed there.

**Tested on the laptop**
- New: `test-home.py` early, reader, reader2, hold, slow01, slow3, slow8; `test-gallery.py` folders; `test-remote-idle.py`. The hold helpers in the other tests now send button 9 too.
- `tests/fake_manager.py` is a window manager that answers after 0.1, 3 or 8 s.
- The old code fails them as the Kindle did: the two GTK warnings; button 9 opens the app; 3 requests and 7 full drawings after a reader, now 1 and 1.
- **No full run passed completely.** The other two sessions kept the laptop busy, and the timing tests lose taps then. The last run: 1219 checks passed, 4 failed (Gallery with 400
  pictures, the weather tap, and twice the processor time of covered pages). Those four parts then passed twice each on their own. A clean full run on a quiet laptop is still to do.
- At most 16 parts of the home's tests run at once now.

**Only the Kindle can show**
- Whether the finger's movement still arrives after button 9. If not: hold, then tap the new place, or use Arrange icons.
- Whether the flashing is gone, and whether its window manager's answer reaches the page (GTK's `map-event`). Look in `inktop/home.log` for "shown, ... after it was asked for". If only
  "no answer" stands there, coming back a second time takes 6 s, and the page is drawn once more after a reader.
- Remote's page: how much of the 7% is left. Also whether `/proc/net/route` changes there when Wi-Fi comes or goes; if not, the name on the Off screen can be a minute old.
- How long the first look at the drive takes with the checksums.

**Changed files:** `kindle/inktop/ui/ui.lua`, `kindle/inktop/ui/remote.lua`, `kindle/inktop/home/front.lua`, `kindle/inktop/home/home.lua`, `kindle/inktop/home/grid.lua`,
`kindle/inktop/system/system.lua`, `kindle/inktop/gallery/gallery.lua`, `kindle/inktop/gallery/scan.lua`, `kindle/inktop/files/files.lua`, `kindle/inktop/lib/kindle.lua`,
`kindle/inktop/lib/gallery-folders.lua` (new), `kindle/inktop/parts/files.txt`, `tests/fake_manager.py` (new), `tests/test-remote-idle.py` (new), `tests/fake_kindle.py`,
`tests/kindle_screen.py`, `tests/ui-trace.lua`, `tests/test-home.py`, `tests/test-files.py`, `tests/test-gallery.py`, `tests/test-pages.py`, `tests/test-remote-page.py`,
`docs/build-log.md`.
Suggested commit message: `Fixes, round 1: press and hold, start warnings, Remote's work, flashing after a reader, Gallery folders`

### A page ends with its window
Built from ui.md, "To build: a page ends with its window", on the laptop only. **Nothing here was on the Kindle.** It gets installed together with version 2.

**What changed,** nearly all of it in `ui/ui.lua`, so it counts for every page
- **Window destroyed by something else:** the page ends at once. A popup that closes does not end its page. If the question "Allow this laptop?" is destroyed, that means Deny.
  If the home's own window is destroyed, `home.sh` starts it again, as after a crash.
- **Each page runs once.** Opening it again first ends the older copy, as if its Close was tapped; one that hangs is killed after 2 seconds. "The same page" means: the same
  LuaJIT in `/tmp` with the same file. The home has its own lock for this.
- **Home gone:** a page gets the number and start time of the home's script (`INKTOP_OPENED_BY`). When that script is gone and the page is covered, it ends, within about 40 seconds.
  Before that it asks the Kindle twice whether it is locked; locked or no answer means it stays. A page in front stays. A crash of the home alone does not count.
- **Covered or locked:** Remote's page stops looking for news, and System's clock page stops too. Both catch up when they are seen again. A touch also wakes them, in case the event after
  unlocking got lost.
- Remote's connection never ends with a page.

**Left out: "hidden for 10 seconds ends".** Nothing we measured says whether the Kindle hides pages when it locks, so a page cannot tell the two apart. A hidden page now rests,
and ends when its home is gone.

**What still runs while covered**
- A page opened by the home looks every 30 seconds whether that home is there. That reads one small file.
- While a command or a file action runs, its page checks every second that the output does not fill `/tmp`.
- The home's timer comes once a minute, as before, and draws nothing.

**Good to know:** opening Files again while it copies in the background stops that copy, as Close does. A page opened from the library, not from the home, has no home to miss:
it stays until it is closed, but rests.

**Tested on the laptop,** `tests/test-pages.py`, 46 checks, with Remote, note, Browser, Dashboard, Files, Gallery, Commands and System:
- window destroyed; opened twice; four at the same moment; an older copy that hangs; the same file in another folder is left alone.
- home gone with the page in front, covered, and hidden. Also with the real home killed.
- locked with the home gone, also with the event late or the answer missing: the same page stays, with what was typed. A keyboard or dialog in front: every page stays.
- processor time of a covered page: nothing repeated, under 0.3 ms in 3 seconds. Remote's old page used 1 to 2 ms every time, and more for the programs it started.
- The old code fails these tests, as it should.
- `tests/run-all.sh` ran twice at the end. **The first run failed** in Gallery, the home and the new test: taps got lost and times were off while the new test ran 17 parts at once.
  Gallery's and the home's failed parts then passed 4 times each on their own. The new test now runs 6 parts at once, and the second run passed: 1093 checks.

**Only the Kindle can show**
- What the window manager does to a page when the Kindle locks: hides it, covers it, or neither. Then the rule left out can be looked at again.
- Lock and unlock with a half-typed name in Files: the page and the text must still be there. The same with Amazon's keyboard and a Wi-Fi dialog in front.
- That a covered Remote page uses about 0% there, and that opening Remote twice leaves one.
- Whether its GLib can end an older copy the polite way (`g_unix_signal_add`). If not, it ends without stopping a command it was running.
- **How the two old pages lost their window is still not known.**

**Changed files:** `kindle/inktop/ui/ui.lua`, `kindle/inktop/ui/remote.lua`, `kindle/inktop/system/system.lua`, `kindle/inktop/home/home.lua`, `kindle/inktop/home/home.sh`,
`tests/test-pages.py` (new), `tests/fake_kindle.py`, `docs/build-log.md`.
Suggested commit message: `Pages: end with their window or their home, run once, and rest while covered`

### Remote: the time limit
Built from connect.md, "To build: the time limit", on the laptop only. **Nothing here was on the Kindle.** It gets installed together with version 2.

**What changed**
- **Remote turns off at most 2 hours after it was turned on**, also with a laptop connected, and stays off until turned on by hand. The end is fixed when it is turned
  on. Logins, sessions, "Always allow" or Turn on while it is on do not move it. It counts seconds since the Kindle started, not the clock. The 30 minutes without
  a laptop still count.
- **Setting:** `remote_minutes` in `inktop/settings.conf`. Missing, wrong or over 120 means 120. A change counts from the next time Remote is turned on.
- **Every login checks the end again.** The server starts `connect.sh login` for each session, before the shell or the copy. After the end, or when both background
  parts are gone, it refuses. The popup for a new laptop checks too.
- **A second background part, the watcher,** looks every 2 seconds. If the monitor is gone, the watcher closes Remote; if the watcher is gone, the monitor does.
  If the monitor hangs, the watcher closes Remote 10 seconds after the end, or after 40 seconds if it hangs while turning off.
- **The page** shows "Turns off at 14:35", and afterwards "Remote was on for 2 hours and turned off". The time shown follows a changed clock.
- **The two faults in `take_lock`:** a lock left behind is taken over in one step, so only one of many taps gets it. With a full `/tmp` it gives up after a few tries,
  and the page says that `/tmp` is full.

**What it does not cover**
- A connection of an always allowed laptop that only forwards ports and opens no session does not pass the check at login. It ends when the monitor or the watcher
  closes Remote, normally within about 2 seconds.
- If both background parts are killed at the same moment, the server keeps running and open sessions stay. No new session gets in, and opening Remote's page cleans up.

**Tested on the laptop,** with real SSH logins and limits of a few seconds: idle, an open session, during a copy, the clock set 3 hours ahead and then 5 hours back,
monitor killed, watcher killed, both killed, monitor hanging, on while on, off and on again, 11 wrong or odd values, a full `/tmp` when turning on and while on,
8 programs at once on a left lock. A wake-up after the end was played by freezing both background parts: login, copy and a new laptop were refused.
- The first version of the new lock failed in BusyBox, the Kindle's shell: with many at once, some gave up too early. Fixed, and that test now also runs in BusyBox.
- The full `/tmp` was played by forbidding programs to write into files, because this laptop does not allow a small test disk without `sudo`.
- `tests/run-all.sh` at the end: all passed, 1047 checks. Remote has 171 of them (before: 124), its page 62 (before: 54).

**Only the Kindle can show**
- Sleep past the end: turn Remote on with `remote_minutes=5`, let the Kindle sleep for 10 minutes without the page open, wake it, and try to log in at once. It must be
  refused, and the page must say why. This also shows whether `/proc/uptime` counts sleep there. **If it does not, the limit gets longer by the time asleep.**
- The real 2 hours, with a laptop connected the whole time.
- How long a login takes with the extra check, and whether the watcher costs noticeable battery.
- Turning off at the end over the USB cable.

**Changed files:** `kindle/inktop/connect.sh`, `kindle/inktop/ui/remote.lua`, `laptop/install-home.sh` (the setting in a new settings file), `tests/test-connect.sh`,
`tests/test-remote-page.py`, `tests/ui-trace.lua`, `docs/build-log.md`.
Suggested commit message: `Remote: turn off after 2 hours at most, and close if a background part dies`

### Version 2
Built in the plan's order, on the laptop only. **Nothing here was on the Kindle.** Nothing was copied, committed, pushed or staged. How to try it:
[morning-test.md](morning-test.md).

**What changed**
- **Coming back** (`home/front.lua`). The log of the first test shows that the time limit ran out before Amazon's home had opened. Now it counts from that opening,
  however late it comes, and being covered within 5 seconds afterwards counts as not done: up to 3 tries. Tested with an opening 25 s late and a page that
  stood still until then.
  - **Why the page was silent for 25 s is not proven.** My best guess is a call to the Kindle's message system that waited for its own limit of 25 s. The log now names
    anything that is slow ("slow:") and says when the page stood still.
- **Home:** nine tiles on a grid of six across, moved by holding and dragging, saved for each app. No box behind clock and weather; the letters get a colour that fits the
  picture. Dark mode has a darkened wallpaper and black tiles. The weather's time shows after a tap. Read opens KOReader or Verso.
- **System:** rows for Clock, Weather place, Reader, Dashboard, Commands, Reset icon layout, About Inktop. Four clocks in one module, `lib/clock.lua`. The takeover
  switch and its library item are gone; an old `takeover=` line does no harm.
- **Browser:** one tile. Start page with search and bookmarks, "Page 1 of 4", swipes, and Open in Amazon's browser.
- **Gallery** (`gallery/`) in place of Wallpaper: by day, whole page, menu, selecting, delete that asks. **Find wallpapers** in it: only the typed words go out, always
  family-safe and upright; answers and pictures are read by programs without rights.
- **Files and Commands** have the new page style.
- **Clean-up:** Kindle Check, Remote Check and Window Test are in `tests/kindle/` and never installed. Updating the home updates the other installed parts too, because
  they share files; the other installers refuse a home of another version. Uninstalling removes the old checks and what they wrote.
- **Dashboard:** clock and weather as on the home, over the wallpaper, a card with the book and one with the month. Still only a preview.
- `inktop/version` is 0.2. For the owner's Kindle: `reader=verso` is set by tapping System, Reader. An update does not change settings.

**Failed on the way, fixed**
- The home could jump over an app that was just opening. It now waits 0.4 s for the app to say so.
- After a tap the weather had the wrong colours. Rows in the footer could be erased in places.
- Gallery: after a computer gave the drive back, the page stayed on "in use by a computer". Find wallpapers left out some results when a page was only partly full.
- A tile for Commands was still on the home; seen in the pictures, not by a test. There is a check now.
- Two checks of the home failed in one full run because the tests looked too early on a busy laptop. They now wait until the page is at rest; what they check is the same.

**Checks removed, with their feature:** the takeover switch, and the old wallpaper picker (its successor has its own tests). No other check was removed. The home's
  memory check now warms up first: opening 170 apps showed up to 1 MB more in the first 40, and nothing after that. Then 40 more apps may add 200 kB; before it was 600.

**Tests:** `tests/run-all.sh` passed completely three times in a row, about 2 minutes each, without a change in between: **992 checks, none failed**. Remote 124, its page 54, window
base 8, takeover test 30, install 61, home 331, Files 83, Gallery 112, browser 103, dashboard 63, commands 23. All with stand-ins on the laptop. Three earlier full
runs failed: one because files were changed while it ran, the others on checks that looked too early or while the minute changed, and on the memory check above.

**Real requests:** Open-Meteo's place search 3, Wallhaven 1 of the 5 allowed. Both answers had the expected form. A real picture from Wallhaven was not downloaded.

**Pictures:** 102, of every screen, light and dark as the eye sees it, in `inktop-night/screens/v2/`, all looked at. Remote's pages did not change and are not among them.
The strip of Amazon's status bar is left empty, and System's list of programs shows the laptop's.

**Not proven, only the Kindle can show it**
- Whether coming back now works every time, after Amazon's home, KOReader and Verso.
- How fast the outline follows a finger, and whether Amazon's own swipes get in the way of dragging or turning pages.
- Whether Classic's font loads with the Kindle's FreeType and cairo. If not, Bold is drawn, and the page Clock says "font missing".
- Whether the Kindle's picture library can save JPEG and PNG, which Rotate needs, and how fast small pictures are made.
- Space in `/tmp` with the Gallery open: up to about 7 MB.
- Whether switching dark mode gives one full refresh, and whether a tap on the weather really does not flash.
- Secure connections to Wallhaven and the place search with the Kindle's `curl`.
- Remote after the changes to `ui.lua`. On the laptop it passes the same checks as before.

**Files:** changed `docs/build-log.md`, `docs/morning-test.md`, `kindle/inktop/ui/` (`ui.lua`, `style.lua`), `laptop/`, `tests/`; new or rewritten `kindle/documents/Inktop.sh`,
`kindle/inktop/` (`app.sh`, `actions`, `apps`, `browser`, `commands`, `dashboard`, `files`, `fonts`, `gallery`, `home`, `icons`, `lib`, `parts`, `saved`, `system`, `version`);
moved to `tests/kindle/`: the three checks and `window-test.lua`; removed `docs/design/icons/koreader.svg`.
Since the first version was never committed, one commit can hold both. Suggested message: `Add the home, Files, Gallery, browser, dashboard and commands`

### Fix run
Night of 2026-12-27, laptop only. **Nothing here was on the Kindle.** "Shown" means: seen failing with last night's program, passing with the new one.

**Faults in the program, fixed**
- **Two quick taps on Inktop** (`home/home.sh`). Shown: a second tap just after the folder was made, or while "open" hands over to "run", deleted
  the folder of the home that was starting and started a second one. Now a lock file, `/tmp/inktop-home.lock`, holds the number of the one
  process that may touch the folder. It appears together with its number, passes from "open" to "run" without a gap, and goes last.
  - A lock left by a crash is cleared by one tap only, also with eight at once. The page a killed script left behind is ended too.
  - A mistake of mine on the way, found by the full run: clearing a stale lock could kill another program that had got the same number since.
    It now only ends a group that holds a program from Inktop's own folder. There is a check for it.
- **"Not while the Kindle is locked" and "not while a computer has the drive": the program was wrong.** Each kind of event comes from its own
  program, so "Amazon's home has opened" can arrive before "locked" or "a computer has the drive". Shown: with those events 1 second late, exactly
  these two checks fail and the home jumps to the front. Now it also asks the Kindle just before it comes to the front: `state` of
  `com.lab126.powerd`, and whether the drive is there. If something is in the way, it looks again each second, later every 5.
- The drive given back but not there within 1 second: the home stayed blocked until the next cable event. Now it keeps looking.
- **Home: the weather line was cut**, "Partly cloudy 18° / 2...". It has more room now, and gets smaller before it is cut. The panels behind
  clock and weather changed width with it: 520 and 472 instead of 552 and 392. The longest text has a check.

**Faults in the tests, fixed. No check was removed or made easier**
- **The hang of `test-connect.sh`.** The folder the stopped run left in `/tmp` shows that only its part `page` had not finished, and that it had not
  got past opening its nested screen. Cause: the test took a screen number from its process number, and the X library also tries network port
  6000 + that number while the screen is not ready. Number 379 gives port 6379, where this laptop runs Redis, which accepts and never answers. Shown: 12
  of 12 tries hang with 379, none of 12 with 380. The chance is 1 in 900 for each screen, so the redirected input had nothing to do with it. The
  number of the stopped run itself was not recorded.
- Two tests could also get the same screen number, by calculation up to 1 run in 3, and then disturb each other; shown with two home tests on one screen. Now the
  screen picks its own free number and says when it is ready, and opening it can no longer wait for ever.
- "Two quick taps" failed in one more way: the test looked after 3 seconds, ready or not. It now waits for the page, and also counts the starts.
- Dashboard preview, failed once tonight: the test moved System's window before it was on the screen, so its tap landed one row too low. It now
  waits for the window. Files: its test looked for programs named like some of Remote's test, and tapped before the page took taps.
- Remote's test read the page's state at the moment `off` returned; the last state is written just after that. It now waits up to 3 seconds.
- **Time limits:** 330 seconds for each test in `run-all.sh`, 240 for each part. What hangs is stopped, named and counts as failed. Tried with a part
  that never ends.

**Pictures**, sample data, in `inktop-night/screens/`, all looked at: home with Ridges and weather, without wallpaper, dark as seen; System, Files,
keyboard, Web's start page and a page, wallpaper picker, dashboard and its preview. The block of tiles is centred both ways. Only the weather line had
to be fixed. The strip for Amazon's status bar is left empty. System's list of programs shows the laptop's.

**Found, not changed, for the owner to decide** (Remote was not to change):
- `connect.sh` has a small gap in its own lock: it is made first and gets its number a moment later. A second tap in between takes the lock as well.
  Shown with its lock alone, not with a real tap.
- If its lock folder cannot be made at all, for example when `/tmp` is full, `connect.sh` tries for ever without a pause. Shown the same way.

**Unproven**
- `state` of `com.lab126.powerd` is known from forum posts about other Kindles, not checked on this one. If it is missing or says something else, only
  the events count, as before. Asking it takes a moment before each jump; how long on the Kindle is not known.
- Whether events really overtake each other on the Kindle. On the laptop they did only when delayed on purpose.
- The new lock on the Kindle. On the laptop it also passed with BusyBox's tools, five rounds of eight at once.
- Everything listed in [overnight.md](overnight.md) under "Unproven".

**Tests:** `tests/run-all.sh` passed completely three times in a row, about 2 minutes each, without a change in between: **647 checks, none failed**.
Remote 124, its page 54, window base 8, takeover test 30, install 50, home 125 (was 111), Files 89, browser 92, dashboard 52, commands 23. All with
stand-ins on the laptop. Two earlier full runs tonight failed; what they showed is fixed above. To find the hang, the parts of `test-connect.sh` ran
about 1100 times with last night's program, three copies at once. None hung; four runs failed because the state was read too early.

FIX RUN DONE

### Overnight build
- **Overnight: home, Files, browser, dashboard and saved commands built. Tested on the laptop only. NOTHING of this was on the Kindle.**
  Decisions and open points are in [overnight.md](overnight.md), the steps to try it in [morning-test.md](morning-test.md).
  - Home: clock, wallpaper, tiles from app files, weather, System, dark mode. Opened by hand it works without the takeover.
  - Takeover: a separate piece with its own switch, off after installing. One jump at `appActivating 1` for Amazon's home, as measured.
    Two crashes in 10 minutes: it gives up. `DESKTOP_OFF`, Kindle home, `home.sh off` and a restart are the ways back.
  - On-screen keyboard; Files with actions; wallpaper picker; a light browser called Web; a picture of the dashboard with a preview
    in System, not on the lock screen; saved commands.
  - Each part has its own install and uninstall script and list of files (`inktop/parts/`). A shared file goes with the last part that
    needs it. `uninstall-remote.sh` now leaves the files the other parts still need.
  - Tests, all with stand-ins for the Kindle: 633 checks, none failed. Remote 124, its page 54, window base 8, takeover test 30, install 50,
    home 111, Files 89, browser 92, dashboard 52, commands 23. The install tests also passed with BusyBox's shell.
  - For real, but from the laptop: the weather was fetched from Open-Meteo, and the browser opened a DuckDuckGo search, a Wikipedia
    page and example.com.
  - Failed on the way and fixed: the first full run broke the old takeover test, because the window base described `clock_gettime`
    differently.
  - `ui.lua` changed, and Remote uses it. Remote behaves as before in its laptop tests; on the Kindle that is **not** tested again.

## 2026-12-26
- **Step 2, part 1, takeover test: done on the Kindle. Our page comes back by itself, so part 4 can go ahead as planned.** The owner says
  everything works and accepts the speed. The test is removed from the Kindle; it stays in `tests/takeover/` until part 4 is built.

  | Case | Result |
  | --- | --- |
  | Close the browser | Back every time. Last version: 1.3 s after the event, with one jump, twice |
  | Close Settings | Amazon's home comes with the same event. Coming back passed, says the owner |
  | Close kTerm or Remote opened from our page | Our page shows again without doing anything |
  | Close KOReader | Back after Amazon's home has opened: KOReader's script needs 3 to 9 s for that, once 25 s. An earlier version failed twice, after 8 to 10 jumps in a row. The last version was not tried with KOReader |
  | Clock while KOReader runs or the Kindle is locked | Stands still. Nobody reported it on a book |
  | Lock and unlock, on our page and in the browser | What was in front was in front again, once each |
  | Kindle home, then paused | Amazon's home stayed, also with its store; a tap in the library brought ours back |
  | Signal | `appActivating 0 or 1 "<app>"` from `appmgrd`. No need to ask again and again |
  | Memory | 139 to 192 MB available, our page 7.6 MB |
  | Not tested | Plugging in the cable, Amazon's Wi-Fi password window, keyboard and alerts over our page, the approval popup over it, three times for every case, battery use |
  | Not described | Whether Amazon's home flashes first. By the log it is in front for about 1 s |

  For part 4:
  - Jump once, at `appActivating 1 "com.lab126.KPPMainApp"`, by hiding and showing the window. `gtk_window_present` does nothing here. Any
    earlier and Amazon's home goes over it again. Opening `com.lab126.booklet.home` leads to `KPPMainApp`.
  - A tap in the library puts the launcher `tech.hackerdude.shell_integration.launcher` in front first. It is not an app the user opened.
  - Opening an app from our page must end any coming back that is still going on.
  - KOReader pauses the window manager (`awesome` in state T). Send it nothing then, or it all happens at once afterwards. Start KOReader with
    `--asap`, as its library item does.
  - File names that differ only in capital letters overwrite each other on the Kindle's drive.
  - The browser works, but opened without an address it goes to the last page visited, and amazon.in stays blank: its robot check needs
    scripts this old browser cannot handle. Seen in pictures of the screen: Wikipedia, Google and DuckDuckGo show well, amazon.com mostly.
    Our row opens `app://com.lab126.browser?view=https://lite.duckduckgo.com/lite/`, in about 1 s. `=` and `&` in an address have to be encoded.
  - Laptop: 30 checks, also with BusyBox's tools. The laptop tests now use a screen that is never shown, so nothing pops up.
- **Approval popup and list of allowed laptops: passed on the Kindle.** Removing the laptop, then Deny, Allow once and Always allow all
  worked, says the owner; the Kindle's log shows the same three answers.
- **30 minutes: passed on the Kindle.** The owner marked it as passed earlier; at 23:10 the log also shows it: "No laptop was connected for
  30 minutes". Staying awake until then: marked as passed by the owner.
  - But a laptop had connected twice just before, for 1 and 6 seconds. Such short connections could be missed. Fixed: every login
    now starts the 30 minutes again. Tested on the laptop, copied to the Kindle, not tried there.
- **Uninstall and install again: passed on the Kindle.** It removed exactly Remote's 9 files and its log, and kept the list of laptops and the Kindle's key,
  as answered. `check.txt` and `check-remote.txt` from the old checks stay, because this script did not put them there. Remote was gone from the
  library; after installing again it opened and turned on.
- **USB cable network: passed on the Kindle, with one limit.** The laptop got a terminal over the cable, and turning off with the
  cable still in ended it. The drive comes back only after unplugging and plugging in again. The Off page now says so (that text is only
  tested on the laptop). A fake plug-in signal might avoid it; not tried, as it could confuse Amazon's software.
  First try, stopped on the laptop: `connect.sh` added the network for all users of the laptop, and that asked for an
  administrator's password. It now adds it for this user only.
- **Phone hotspot and changed address: passed on the Kindle.** Remote turned off by itself when the network changed. At first the Kindle did not list the
  hotspot; after changing the phone's settings (advice: 2.4 GHz and WPA2) it did. The first try to connect used
  the home Wi-Fi's address and failed; with the address Remote showed it worked. The laptop's message now says to use that one.
- **Cable plugged in while Remote is on over Wi-Fi: Remote turned off by itself, on the Kindle.** The Kindle's system log shows the drive
  opening and Wi-Fi dropping within 1 second, and the sleep setting back at 0 after 5 seconds. Because Wi-Fi goes first, the laptop gets
  no goodbye: the open terminal froze, and ended with "Broken pipe" after unplugging. Remote's page gave the
  cable as the reason. Tried again with the fix below: the terminal ended by itself and said the Kindle can't be reached.
- **A laptop that changes networks: found on the Kindle and fixed.** The laptop's half of the
  fix was seen working in the cable test; the Kindle's half is only tested on the laptop. The terminal froze for about 45
  seconds, then ended with a timeout. Now it ends after about 15 to 20 seconds and says what to check. The Kindle also drops such a laptop
  after about a minute; before, it could count as connected for hours, and the 30 minutes would not start.
  Laptop tests now: 124 of the connection, 54 of the page, list and popup, 8 of the first-window test.
- **The rest of Remote is built: approval popup, list of allowed laptops, and the cable. Tested on the laptop, installed on the Kindle,
  not used there yet.** The owner asked to finish it all first and test it together.
  - `ui/ask.lua` listens for new laptops while Remote is on; `ui/approve.lua` is the popup; `connect.sh` keeps the list. One request at a
    time, 10 seconds of rest after a Deny. Removing a laptop ends its sessions.
  - The cable: `connect.sh on cable` asks Amazon's `volumd` for the network, and gives the drive back as the very last step, after the log
    is saved. It does not start while a computer is connected. **Switching has never been tried on this Kindle.** UsbNetLite's
    source warns that two other models could crash when switching back while unplugged; whether this one can is not known.
  - Laptop tests: 116 checks with real SSH logins, 53 of the page, list and popup, 8 of the first-window test; also with BusyBox's tools.
  - On the Kindle, only this was tried: the listener starts and answers a well-formed request, on 127.0.0.1, and
    denies it when nobody can be asked.
- **Open test 1, off by tap with a session open: passed on the Kindle.** The owner saw all screens as planned and nothing cut off.
  The session ended when Remote turned off, and new connections were refused. The sleep setting was back at 0 afterwards.
  - Changed after it, at the owner's wish: two thin buttons side by side, and "Turn off" only.
- **Remote's page: built, tested on the laptop, and running on the Kindle.** Off, starting, on and problem, on the window base.
  - `connect.sh` no longer paints on the screen or uses timers. It writes what is going on to `/tmp/inktop-remote.state`;
    `ui/remote.lua` shows that file and starts `connect.sh on` or `off`. So closing the page, or a crash of it, leaves Remote on.
  - The page looks once a second and draws only what changed: laptops coming and going, the time it will turn off, and Off with the
    reason when it turns off by itself. If the background part dies, the page turns off what is left and says so.
  - Laptops are counted by login, not by connection: two sessions from one laptop count once, and a login that fails does not
    count. The 30 minutes now also start from the last real login.
  - The SSH server's messages were lost, because it drops them when it goes to the background by itself. It now stays in the
    foreground of its own process, and they are in the log. That log stays on the Kindle, and holds laptops' addresses.
  - Without KOReader the page cannot open: tapping Remote then does nothing visible. The installer checks for it.
  - Laptop tests: 74 checks with real SSH logins, also with BusyBox's text tools; 32 of the page with a stand-in for `connect.sh`;
    8 of the first-window test. The page also ran with the real `connect.sh`: on, a laptop, a crash, off, a changed address.
- Window Test was deleted from the Kindle: the library item, `window-test.lua` and its files in `/tmp`.
- **First-window test on the Kindle, third round: the popup shows over home and over kTerm. The opening time is just missed.**
  - Popup, started from the background: in the middle and 880x480 both times, 0.5 s over home and 0.6 s over kTerm. Close worked both
    times, and the same app was in front afterwards.
  - Touches outside it, over kTerm: 10, and the screen did not change. Over home: not tried, no touch was made there.
  - Opening the page from a tap: 2.2 s, twice. Just over the target of 2 s. The test's own screen watcher was taking about 40% of the
    processor, so this is probably too high. `tests/window-watch.lua` can now watch touches only; to be measured again with that.
  - Memory 1.6 MB not shared with others. The inverted button is in screen memory after 40 to 89 ms.
  - Run again with touches watched only: the page opened 2.1 s after the tap (one run), still just over the target. The launcher takes
    the first 0.6 s, before our script starts.
  - Popup over home again: 14 touches outside it, none reached our window, and home was still the app in front afterwards.
  - The owner saw nothing open behind the popup.
  - Opening again from a tap, touches watched only: 2.1 s with dark mode off and 2.3 s with it on. So 2.1 to 2.3 s in three runs: the
    target of 2 s is **missed**.
  - Dark mode, switched from Amazon's own panel over our open page, on and then off: our window stayed open and Close worked after both.
    No touch in the panel reached our page.
  - The setting reads `Y8INV` when on and `Y8` when off. The event `nightModeStateChanged` came both times, and our window knew the new
    setting about 0.1 s after the display changed. The page also opened with dark mode already on, and knew it.
  - Seen by the owner in dark mode: the picture we correct looked normal. The owner did not describe the plain picture or the text.
  - The owner accepts the opening time for now. The test is finished.
- **Dark mode, read from the Kindle's window manager (tried in the third round above):** `epdcMode` of `com.lab126.winmgr` holds it and reads `Y8` now, with
  dark mode off. Setting it changes the display's grey mode for the whole screen, refreshes everything, and sends the event
  `nightModeStateChanged`. So our windows should be inverted too, and only pictures need correcting. The first-window test checks it.
- **First-window test on the Kindle, second round: parts 1 and 2 pass except the opening time.** Paused there by the owner.
  - One tap on Close closed the page. All 38 touches reached our window, none went through. Home was never seen in between.
  - The library came back exactly as before, 1.5 s after Close and 1.3 s after `kill -9`.
  - Memory, measured from outside: 7.3 MB in use, 1.5 MB of it not shared with others. Target 30 MB: met.
  - Tap: the inverted button is in screen memory after about 50 ms. The delay of the e-ink itself is not measured.
  - Opening took 2.7 s from the touch: missed. The page was drawn twice, and loading the fonts held it up. Changed: it asks for its
    real size before drawing, and loads the fonts while the window manager works. Started from the laptop, three times, it now takes
    0.6 to 0.7 s and draws once. **Not measured from a real tap yet**; the launcher adds 0.5 to 0.7 s.
  - Still to run: opening from a tap, the popup over home and over kTerm, and dark mode.
- **First-window test, first round: part 1 was run twice on the Kindle. It failed; stopped there.** Parts 2 to 6 (kill, popups, dark mode) not run yet.
  - Failed: Close lay past the bottom edge, and only its top line showed. The window manager moves the page 101 px down, below the
    status bar, and shortens it from 1448 to 1347 after it was drawn; our window did not notice. Fixed, and `tests/test-window.py` now
    imitates it: 8 checks pass on the laptop. Tested on the Kindle in the second round.
  - Opening: 1.6 and 1.7 s from the start of our script, but 2.3 s from the touch, because the launcher takes about 0.7 s first. The
    target of 2 s is met only without the launcher. About 1.2 s of it is between creating the window and its first drawing.
  - Tap: a touch reaches us in 2 to 9 ms and the inverted button is in screen memory 27 to 53 ms later. The e-ink itself cannot be
    measured this way.
  - Memory: the window's own count says 2 MB. That is less than on the laptop (10 MB), so it is not trusted until checked another way.
  - Home never came back in between, going by checksums of the screen: library, a blank white screen for about 1.2 s, our window.
  - Touches: all 18 in the first run reached our window. In the second, 14 of 16 did; the other two are
    unexplained; the owner saw no panel open. It did not happen again in the second round. The library came back after Close both times.
- First-window test as first written, before it was run: `kindle/inktop/ui/` holds the start of the window base (`ui.lua`: page, popup,
  text, button), the look (`style.lua`) and the test (`window-test.lua`). The library item is `Window Test`. It runs from a copy in
  `/tmp`, so that `/mnt/us` stays free for the laptop and KOReader's own libraries stay out of the window.
  On the laptop, in a nested screen: the page and popup open, Close inverts and closes, sliding off Close does nothing, about 10 MB.
- **The timed messages were run on the Kindle, and they are not good enough.** Home does come back by itself, but the order is:
  "Done running" from the launcher, home, the address and code, home again. A touch in between still opens things. The owner
  rejected this. Remote needs a real window with buttons, not painted text and timers.
  - The launcher prints the script's output with FBInk unless the script has the line `# DontUseFBInk`.
  - It also stays the app in front until its script ends, so a window should be opened by that script itself.
  - GTK 2, X11 and the awesome window manager are on the Kindle. No compiler for the Kindle is set up on the laptop.
- **Turning Remote off with two sessions open was tested on the Kindle**, started from the laptop, not by a tap: both sessions ended, the
  sleep setting went back to 0, and no firewall rule, process or folder was left.
- After Remote was turned off and tapped on again, the laptop reconnected without asking about the code: the Kindle kept its key.
- Kindle Check and Remote Check were removed from the Kindle at the owner's request. They stay in the repository.
- **Fault found on the Kindle:** "Remote is ON" stayed on a white screen, while touches still reached the home app under it and
  opened things. The text is painted with `eips`, which is not a window. Asking `com.lab126.appmgrd` to start
  `app://com.lab126.booklet.home` changed the picture (checked by comparing the screen memory) with Remote still on.
  Remote now does that itself: after about 45 seconds for the address and code, 13 for other messages, and only while the home app is
  in front. 55 checks passed on the laptop; for the Kindle see above. Until the text goes, touches still pass
  through it. The approval popup needs a real window for this reason.
- **Remote was run on the Kindle for the first time, over home Wi-Fi, and works.** Tested there:
  - One tap turns it on. The fingerprint on the Kindle and on the laptop were the same. A terminal opens as root.
  - A key that was not added is refused. Passwords are not offered; the only way in is a key.
  - `scp`, old-style `scp -O` and `sftp` copy a file to the Kindle unchanged, and `scp` copies one back.
  - It listens on the Wi-Fi address only, with one incoming and one outgoing firewall rule. The keep-awake setting reads 1.
    216 MB of memory is available with it on.
  - Not tested yet: turning it off with a session open, the sleep setting afterwards, a phone hotspot, a changed address, plugging in
    the cable while it is on, the 30 minutes, uninstalling, and whether the Kindle really stays awake.
- The laptop's settings file also answers to `inktop-kindle`. With one `Include` line in `~/.ssh/config`, plain `ssh inktop-kindle` works.
- **Remote over Wi-Fi, version 1, is written.** Run on the Kindle later, see above. No popup and no cable network.
  - `kindle/inktop/connect.sh` replaces the cable draft. It runs from `/tmp`. A background part, the monitor, turns Remote off when:
    it is tapped again, the address changes, Wi-Fi is lost, a computer takes the cable, the server stops, or nobody has been
    connected for 30 minutes in a row. It then ends all sessions, closes the firewall and restores the sleep setting, and names
    anything it could not undo.
  - The Kindle makes its own key before the first connection and shows its fingerprint, worked out with `openssl`.
  - `kindle/inktop/device.conf` holds the model, firmware, Wi-Fi interface and port. Anything else is refused.
  - `laptop/`: `connect.sh` and `add-laptop.sh` rewritten, `install-remote.sh` and `uninstall-remote.sh` new.
  - Review points 1, 2, 3 (without the USB switch), 4, 5, 6, 7 and 9 below are dealt with. Point 8 is only about the cable.
  - Tests: 50 checks passed at first on the laptop, with real logins to KOReader's version of dropbear, built by `tests/build-dropbear.sh`
    (2026.95; the Kindle has 2026.92). They pass again with BusyBox text tools. The Kindle's own commands are stand-ins.
  - Not confirmed yet: that setting `preventScreenSaver` keeps it awake.
  - A program started over SSH that detaches itself completely can outlive "off". Its connection does not.
- **Remote Check was run on the Kindle, first version. The USB part failed; the rest worked.** It showed:
  - `wlan0` is the Wi-Fi interface and `ifconfig` gives its address. `cmState` of `com.lab126.wifid` reads CONNECTED.
  - `preventScreenSaver` can be read and set; it reads 0. Setting it was not tried.
  - `/tmp` is a link to `/var/tmp`, in memory, 56 MB free. KOReader's dropbear 2026.92 starts from there.
  - `openssl`, `sha256sum` and `base64` are there and give the right result. There is no `ssh-keygen` or `dropbearkey`.
  - The firewall drops incoming connections unless a rule allows them. Port 2022 is free.
  - USB without a cable: the controller's state is "not attached", and `driveModeState` of `com.lab126.volumd` is 0.
  - The library drew over the message asking for the cable, and a change in free space made the script stop early. Both were fixed.
- **Remote Check, fixed version, was run on the Kindle and finished, with the cable in the laptop.** While the laptop has the drive:
  - the controller's state is "configured", `driveModeState` is 1, `userstoreIsAvailable` is 0, and `/mnt/base-us` is gone.
  - `/mnt/us` stays in the list of mounts, so it says nothing. Remote used it as one of three signs; it now uses `/mnt/base-us`.
  - After ejecting, with the cable still in, the drive is back but the controller still says "configured". Remote treats that as
    connected, so the owner has to unplug first. Unplugged, all of it returns to normal.
- After that, Remote's lasting messages are drawn again after 5 seconds, because the library would have covered the address and code
  too. It also asks `driveModeState`. 53 checks pass on the laptop.
- **Kindle Check was run on the Kindle** by tapping it in the library, and it finished. Only reading was tested. It showed:
  - Firmware 5.15.1.1, kernel 4.1.15-lab126, armv7l. Library launchers run as root.
  - Board `amzn,imx6sll-rex`, visible screen 1072x1448, 8-bit grey, rotation value 3. This fits a Paperwhite 4. The Kindle does not
    give its sales name; the match comes from board plus screen size, because other models can share the board.
  - Memory: 490 MB, 218 MB available with Amazon's interface running. `/mnt/us`: 6.2 GB, 6.1 GB free.
  - `g_ether` and `g_mass_storage` are both there as modules. `g_mass_storage` was loaded.
  - `useUsbForNetwork` exists and reads 0. Setting it to 1 has not been tried.
  - KOReader's `dropbear`, terminal devices, and all six commands Remote needs are there.
  - Registered app names: Settings `com.lab126.booklet.settings`, browser `com.lab126.browser`, Amazon's home `com.lab126.booklet.home`
    and `com.lab126.KPPMainApp`, picture viewer `com.lab126.booklet.imageviewer`. Registered only; opening them was not tried.
  - Only the renamed updaters, `otaupd.bck` and `otav3.bck`, are in `/usr/bin`. `lab126_gui` is running.
  - Plain `date` prints a garbled time zone. The clock should ask for the parts it needs, such as `date +%H:%M`.
- Kindle Check reviewed. Every command only reads; the one file it writes is `/mnt/us/inktop/check.txt`. Added: which user it runs
  as, model name, visible screen size, terminal devices, and whether the tools Remote needs exist. Dry run on the laptop: a missing
  command is noted in the file and the rest continues. Then run on the Kindle, see above.
- Remote draft reviewed, not changed and not run on the Kindle. The 14 laptop checks still pass, but they use stand-ins. Compared with
  the current public source of KOReader's SSH server and UsbNetLite. To fix in step 1, before its first run:
  1. No model or firmware check: it only looks for `g_ether`, so it would change USB on an untested Kindle.
  2. Turning off stops the SSH listener but not sessions already open. Their processes stay behind.
  3. After switching back to the drive, the script, and any open session, may still be using `/mnt/us`, and it still writes
     `connect.log` there. The laptop may own the drive by then. Run from `/tmp` and finish writing before the switch.
  4. The idle timer looks once every 30 minutes, so it can switch off seconds after someone disconnects. The "30 to 60 minutes
     with nobody connected" written below is wrong: it is 0 to 30 minutes after the last disconnect.
  5. Failure messages say the cable is a normal drive again even when the switch back did not work.
  6. "Details are in connect.log" is wrong: without `-E` the SSH server writes to the system log.
  7. `-r host_key` does nothing useful. The server makes its keys in `ssh/settings/SSH/dropbear_*_host_key`, which the
     `host_key*` line in `.gitignore` does not match.
  8. `laptop/connect.sh` also accepts USB id 0525:a4a2, which any Linux gadget can use, not only a Kindle.
  9. No uninstall script yet. The IP address and USB details are not in a device settings file.
  Only the Kindle can answer: does the cable switch work on 5.15.1.1, and does `usb0` keep its address when the cable is plugged in later?
- Renamed to Inktop everywhere, including the folder on the Kindle (`/mnt/us/inktop`). Checks run again and pass.
- Connect, first version: `kindle/inktop/connect.sh`, a **Remote** library item (first named Connect), `laptop/connect.sh` and `laptop/add-laptop.sh`
  (Linux with NetworkManager only). Tap to turn on, tap to turn off. Off by itself after 30 to 60 minutes with nobody connected.
  Keys only, on the cable's address only. If a step fails it switches back to the USB drive. A restart also does.
- `tests/test-connect.sh`: 14 checks pass on the laptop, using stand-ins for the Kindle's commands. Not run on the Kindle.
  `laptop/connect.sh` has only been syntax-checked, since it needs the real Kindle.
- `Kindle Check` written. Syntax checked on the laptop. Not run on the Kindle.
