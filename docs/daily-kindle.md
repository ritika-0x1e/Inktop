# Daily on the Kindle

What the Kindle side of Daily looks like, how it is installed, and in which order it is built. What Daily does is in [daily.md](daily.md); this page does not repeat it. Status, 2 January 2027: design approved by the owner, nothing built. First comes the lock screen test below. No Daily code for the Kindle before its result.

## The design
- [design/daily-kindle/daily-kindle-design.html](design/daily-kindle/daily-kindle-design.html) is the approved look: 20 screens in light and dark, 2 charging clocks. Every size in its CSS is a real Kindle pixel on 1072 x 1448; the page only shows them at half size. All content is made up.
- Rebuild exactly these screens. Where the design leaves something open, ask; do not invent.
- It replaces the phone's design and docs/ui.md for these pages: Daily's own slim bar on top (96 px) with Back, title, actions and the house. No bar at the bottom, except on Daily's home.
- **Greys** are only the 16 an e-ink screen normally shows, in steps of 17 (#111111). No grain, no shadow. Light and dark are two own sets, not the opposite of each other. The display inverts in dark mode, so there the page hands over 255 minus the dark value. A picture is copied with `gdk_draw_drawable`, never with cairo, which turns larger ones round once more.
- **Home and the lock screen on battery** share one grid (`apps/daily/shared/layout.json`) at the same place, so cards do not jump on lock and unlock. Only the lines above and below the grid differ.
- A month with six weeks gets lower rows, 69 px, in the same card.
- **Buttons look slim** but take the touch up to half the gap to the next part, at least 80 px high.
- Pages turn with Previous and Next, in Notes also by the folded corner, and with a sideways swipe. Nothing scrolls.
- Fonts: DM Serif Display and Inter, as TTF or OTF files with their licences. Nobody has tried woff2 on the Kindle.

## Behaviour that the phone does not have
- **Notes:** you type on the line itself. There is no text line above the keyboard, and no Clear or Paste. Only the changed line is redrawn. If the keyboard would cover the note in use, the page moves up by whole lines. The key with the small keyboard hides it. Saved while typing and on leaving.
- **Pencil menu:** slim, light grey, in the one line below the note; for the last visible line, above it.
- **Widgets:** two columns, "Enable tile" and "Use on lock screen". The second switch shows only while the tile is enabled. Its setting is kept while the tile is off. The phone's Widgets page gets the same.
- **Set on the phone only:** LeetCode user name, folder and file of the expenses, arranging the dashboard. The Kindle shows them.
- **Nothing connected:** Notes, Calendar and Exercise work. LeetCode says "Set up on the phone", Expenses "Not connected". The bar says "On this Kindle only" and "Connect the phone".
- **Charging clock:** landscape over the home's wallpaper. Time, date and weather are black or white by the picture behind them, with a thin edge.

## Files
- Source `apps/daily/kindle/`, on the Kindle `inktop/daily/`, tile in `inktop/apps/`, list in `apps/daily/kindle/parts.txt`, installed by `laptop/install-app.sh`.
- The installer must learn to take files from `apps/daily/shared/` as well, without copying them in the repository.
- The owner's data lies in `inktop/state/daily/`, outside `inktop/daily/`, so an update or uninstall never touches it.
- The rules of `apps/daily/shared/` are JavaScript. The Kindle has them again in Lua and must pass the same samples.

To do before step 3:
- **Installer:** `source_of` in `laptop/parts.sh` needs the rule for `apps/daily/shared/`. `tests/test-install.sh` expects today that Draw is the only app and that `daily` is refused.
- **Keyboard:** `lib/keyboard.lua` always has its own text line with Clear and Paste. Typing on the line itself changes this shared file, so Inktop needs a new version number, and the home is updated before Daily is installed.
- **Fonts:** they and their licence files come with the test. Before they are committed, both are named in [credits.md](credits.md).

## Order
1. The lock screen test below.
2. Lock screen: dashboard on battery, clock while charging, Set as dashboard in the Gallery.
3. Daily offline, after the list under [Files](#files): home, Notes, Calendar, Exercise, Widgets.
4. Connect the phone, sync, the arranged dashboard. Needs build 3 of the phone.
5. Expenses and LeetCode.

Still to be defined, before step 4: the format of a sent layout, of "On the Kindle since", and of the current book in `kindle.txt`.

## Lock screen test
One library item, "Lock Test", in `tests/kindle/Lock Test.sh`. Like Draw Test it is never installed, and copied to the Kindle only when the owner says so, together with the two fonts: in the repository `apps/daily/kindle/fonts/`, with their licences, on the Kindle `inktop/state/lock-test/`. It answers whether steps 2 and 3 can be built as drawn. It changes no system file and starts nothing at power-on.

**Known here:** `powerd` sends `goingToScreenSaver` and `outOfScreenSaver`, and has `state` and `isCharging` to read. While locked, our home and our pages stop drawing; the home wakes 0.5 s after unlocking. Touches go through a picture that is painted straight to the screen.
**From KOReader's public source,** as facts only, its code is not copied: `com.lab126.blanket` has the properties `unload` and `load`, to which it gives the name `screensaver`; `powerd` takes `rtcWakeup` in seconds, only in the state after `readyToSuspend`. Not proven on this Kindle.

### Before it starts
- It refuses on a device that is not tested, while a computer has the drive, and while KOReader, Verso or Remote runs.
- **Passcode:** first look for a way to read whether one is set. If none is proven, the page asks. It runs only after "No passcode"; "yes" or no answer means it does not run.
- The program, its `luajit` and the watcher run from `/tmp`.
- It never sets `preventScreenSaver`, so the power button always works.

### Part 1, not locked
1. **Look:** one page with the 16 greys, the stripes and a line of text in DM Serif Display and in Inter, loaded as TTF or OTF from our own folder, not installed in the system. In light and in dark. Are the greys apart, the stripes clean, the fonts right?
2. **Events:** for one minute it logs every event of `powerd` and the value of `isCharging`, while the owner plugs the charger in and out.
3. **Network:** does any HTTP status come back from `https://www.googleapis.com`? Does `leetcode.com` answer its question of the day? Asked with `curl` directly, certificates checked, because `lib/fetch.lua` cannot send that question and takes some answers for errors. Only whether an answer came and its status are logged. No account, no names.

### Part 2, locked
4. **Way A, first and alone:** Amazon's part is left as it is. Our picture is painted after `goingToScreenSaver`, and again after about 1, 3 and 10 s, in case Amazon draws later. The log says which one was painted when; the owner says which one stayed.
5. **Does it stay** for 10 minutes, also after the Kindle has gone to sleep? Does a tap while locked do nothing? Is it inverted in dark mode?
6. **Unlocking,** from the home and from an open page of ours: one full refresh, then the page from before, with no leftovers?
7. **Charging, with a wall charger,** not a computer: are plugging in and out noticed while locked? Does the landscape clock change each minute for 15 minutes? How much does it flash?
8. **Timed wake:** each hour the picture changes. The timer is set anew after every wake. Each step is logged by itself: asked, accepted, woke, drew. Accepted is no proof that it woke.
9. **Battery:** one night with the timed wake and one without, with the same Wi-Fi setting and about the same charge at the start. The night without only notes the start and the end, and never wakes the Kindle.

### Way B, only if A fails
Our own window in full screen, with Amazon's `screensaver` unloaded while the test runs. This changes a running part of Amazon's software, and if our picture fails then, nothing of Amazon's shows until it is loaded again. So:
- The page asks first: "Amazon's lock screen is switched off while the test runs, and switched on again after." The buttons are "Do not run" and "Run". No answer means it does not run.
- **Watcher:** a process of its own, started with `setsid` before anything is unloaded. Every few seconds it looks at the test's process number and start time, and at a small file in `/tmp` that the test renews. If the test is gone or hangs, it loads `screensaver` again. It stands still while the Kindle sleeps, and a hang is counted only in time awake.
- Before unloading, the test leaves a mark in `/tmp`. Every start that finds the mark loads `screensaver` first, and so does every normal end. Without way B nothing of this is touched.
- If the test and its watcher are both killed, only the next start helps, or a restart, as far as we know. The page says so before the question.
- Then the points 5 to 9 again.

### Log and end
- Lines are written to `/tmp` first, and added to `/mnt/us/inktop/state/lock-test.log` only while no computer has the drive. That file is opened for each addition and closed at once. It survives a restart; lines not yet added do not.
- Only times, states, events, percentages and HTTP statuses. Nothing personal.
- "Remove" on its page deletes the log and the copied fonts. The item itself is deleted only when the owner says so.
- On the laptop, `tests/test-lock.py` tries it on the pretended Kindle: every refusal, no answer, a crash, a hang, and the drive taken while it runs. Passing there proves nothing about the lock screen.
- "Lock Test" joins the list of old items in `laptop/parts.sh`, so that uninstalling Inktop removes it too.

If neither way keeps our picture, stop. The owner then decides.
