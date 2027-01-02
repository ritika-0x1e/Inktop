# Fixes from testing
Faults found on the Kindle, fixed apart from the versions. The builder works in the folder and on the branch named in [plan.md](plan.md#three-tracks), logs in `docs/build-log.md`, and does only the
newest round. Laptop only: nothing goes to the Kindle.

## Round 1, from version 2, 2026-12-27
Working on the Kindle, tried by the owner: closing Remote's page, Amazon's home and back, Verso and back. In the log of the first 47 minutes: no crash, and every return worked.

### 1. Holding an icon opens it (first: nothing that needs a long press works)
- **Seen by the owner:** a held icon opens while the finger is still down, so tiles cannot be moved. The long presses in Files and the Gallery use the same code.
- **Cause, read in the Kindle's own log during such a hold:** the Kindle sends more than a computer does.

  | Time | What the Kindle sends |
  | --- | --- |
  | 0 | button 1 down |
  | 0.50 s | button 9 down and, 0.1 ms later, button 9 up. That is its own sign for "held" |
  | 3.14 s, finger lifted | button 1 up |

  `ui.lua` does not look at the number of the button. It takes button 9 for a new touch and its end, which is a tap, 0.1 s before our own long press would have begun at 0.6 s.
- A quick tap comes as button 1 down and up together, 0.1 to 1.4 ms apart, in the same log.
- **Rule:** only button 1 is a finger, in both the press and the release. Every other number is ignored and changes nothing: not the pressed button, the timer, a drag or a swipe.
  Our own timer stays, so it works the same everywhere.
- **Also:** a hold that is given up because the finger moved must not become a tap when it lifts.
- **A second way without a hold:** **Arrange icons** in System, beside Reset icon layout. It goes to the home with the outlines and Done.
- **Test, in the order and times of the table,** with a real button 9 in the nested screen: on a tile, in Files and in the Gallery. The long press begins once, no app opens, and after it a drag
  and a lift work. Also a quick tap with 0.1 ms between down and up, and other buttons (2 to 9) alone, which do nothing.
- **Only the Kindle can show** whether the finger's movement still arrives after button 9. If not, a tap on the tile and a tap on the new place still move it.
- **Passed on the Kindle on 2026-12-27**, after a restart: holding and dragging work. A faint trace of the grid stays afterwards, see round 2, point 11.

### 2. Two GTK warnings at the start
- **Seen in the log:** Amazon's home opened 0.4 s before our page was made. `front.lua` then asked for the front, and `window:raise` hid and showed a window that did not exist yet
  (`gtk_widget_hide` and `gtk_widget_show`: `GTK_IS_WIDGET` failed). The home opened normally.
- **Rule:** nobody asks for the front before the page exists. What was asked for in that time is done once, when it does.
- **Test:** Amazon's home opens before, during and after the page is made. No warning in the log, the page is in front once.

### 3. Remote's page works too much while it is in front
- **Seen:** 21 s of processor time in under 5 minutes, about 7%, with nothing changing. It looks for news every second, and each look costs far too much.
- **Rule:** while nothing changes it does almost nothing: first look whether the state file is another one than before, and ask for the Wi-Fi's name less often. A real change still shows within
  2 seconds, and "Turns off at" and the 30 minutes stay right.
- **Test:** processor time of the page over 30 s with nothing changing, against a limit; every state still shows; the end of a monitor that died is still noticed.

### 4. The screen flashes several times when Verso closes
- **Seen by the owner, and read in the log** of three times that Verso closed:

  | Verso ran for | Our page asks for the front | It is in front | Asked |
  | --- | --- | --- | --- |
  | 378 s | 0.5 s and 3.6 s after Amazon's home had opened | after 3.6 s, covered again at once, back 0.2 s later | twice |
  | 63 s | 0.5 s and 3.4 s | after 3.4 s, covered again at once, back 0.2 s later | twice |
  | 7 s | 0.1 s | after 0.8 s | once, and drawn once more 2.2 s later |

- **Cause:** when Verso closes, the window manager is busy for about 3 s and answers late. Our first request is still waiting when the second is sent. Then both are carried out, one after the
  other, and each hides and shows the page. The third time shows the other fault: a full second drawing of a page that was already right.
- **Not ours:** the picture that Verso puts back, the status bar, and Amazon's home drawing itself.
- **Rule 1:** after a request, wait for its answer, which is the page being shown, before the next one. Ask again only when it was answered and the page is covered, or after 6 s without an answer. The
  other limits in `front.lua` stay, and coming back after Amazon's home and other apps must not get slower.
- **Rule 2:** no second full drawing when the page has been drawn in full since the reader ended. When that is not sure, draw: a book left on the glass is worse than a flash.
- Write each request, its answer and each full drawing into the log, with time and reason.
- **Test:** a window manager that answers after 0.1, 3 and 8 s, and Amazon's home that opens at once, late, or not at all. One request when it is answered within 6 s, one full drawing, and the
  page is right each time.

### 5. The Gallery shows pictures that are not the owner's
- **Seen by the owner:** a book's cover is in the Gallery, and both wallpapers are there twice.
- **Cause, read on the Kindle:** the Gallery looks through every folder that Files shows. The cover comes from `verso/data/covers/`; Verso also keeps one in `verso/cache/`. The second pair of
  wallpapers is in `inktop-version-1/wallpapers/`, the old version that was kept beside the new one, with the same checksums. kTerm's folder has 93 pictures of keys as well.
- **Rule:** the Gallery shows only pictures from a list of folders, not everything except some.
  - Always: `inktop/wallpapers` and `pictures`, with their subfolders, and screenshots in the top folder of the drive (`screenshot*.png` there, nothing else in that folder).
  - Added by the owner: in Files, the menu of a folder has **Show in Gallery**, and for one that was added **Remove from Gallery**. The Gallery's menu lists the added folders, with Remove.
  - Kept in `settings.conf` as `gallery_folders`, so an update keeps it. A folder that is gone is skipped without a message.
  - Never, also not below an added folder: hidden folders, `.sdr` folders, `system`, `documents`, `books`, the folders of readers and other programs (`koreader`, `verso`, `kterm`, `kmc`, `libkh`,
    `extensions`), and old versions of Inktop. In Files these have no Show in Gallery.
- **The same picture twice** in the allowed folders is shown once: same size first, then the same checksum. The one in `inktop/wallpapers` is shown, else the oldest. Delete says when there are more
  copies, and deletes only the one shown.
- Pictures saved from the browser or found with Find wallpapers must land in an allowed folder, so that they appear.
- Nothing is deleted or moved by this fix.
- **Test** with a pretended drive that has all of the above: covers, `.sdr`, an old version, double pictures, a screenshot in the top folder and one elsewhere, an added folder, a removed one, a
  missing one, and an added folder with a reader's folder inside.
- **Old versions:** an install that keeps the old version puts it in `inktop/old/`, where no app looks. This is done by whoever installs; the install script needs no change now.

## Round 2, from the owner's test on 2026-12-27
In this order. Each is wanted by the owner; details by the planning chat. Causes marked "read" come from the code, "seen" from the Kindle.

### 1. Dark mode: the theme goes dark, pictures stay as they are
- **Owner's rule:** "theme should go dark but the pictures dont flip, they should stay as is". This replaces the darkened wallpaper of version 2.
- **Fault, seen:** in dark mode a dark wallpaper became nearly white, and the white clock and weather on it could not be read.
- **Corrected on 2026-12-28:** the cause and the setting below are wrong. See [round 3](#1-dark-mode-pictures-as-they-are-everything-else-dark).
- **Cause, seen:** what the owner saw was, pixel for pixel, the file `/tmp/inktop-wallpaper.inv`. `lib/picture.lua` makes it as a negative, because our docs said that the display inverts
  everything. Text, boxes and tiles do appear inverted. A picture does not. Why is not proven: pictures reach the X server as finished pixels (`gdk_draw_gray_image` into a pixmap in `ui.lua`,
  `pixmap_of`), the rest as drawing colours.
- **Rule for pictures:** wallpaper, Gallery with its small pictures, Browser pictures, covers and previews look exactly the same in both modes. No negative, no darkening. The `.inv` files and
  the darkening go away, also the second file that `picture.lua` writes and the place in `picture_to_file` that reads it.
- **Rule for the rest:** pages, bars, buttons, tiles and text go dark, as now.
- **Clock, date and weather on the home:** white or black by the brightness of the picture behind them, with the thin edge on a mixed picture, the same as in light mode. Without a wallpaper the page
  is black and they are white.
  - Careful: `lib/paper.lua` answers with roles ("text" or "page"), and the display turns the roles round in dark mode but not the picture. So choose what the eye should see first, and then the role. The edge
    and the weather's drawing (`weather-view.lua`, `turned`) follow the same choice.
- **One setting per model** in `device.conf`: does the display invert pictures? No on this one. Nothing else in the code may assume either.
- **A test page** in `tests/kindle/`, for the owner: text, a box, a picture in a pixmap and one drawn another way, side by side, with what each should look like. The laptop's nested screen does not invert,
  so a pass there says little. Tests must imitate the Kindle: invert the drawing colours, not the pictures.
- **To test on the Kindle:** a dark, a light and a mixed wallpaper and none; switching both ways, with the home in front and with an app in front; Gallery and a picture in Browser in both modes; the
  clock previews and the dashboard preview.

### 2. Protected places
- **Fault, seen:** Move and Copy in the Gallery offer `kterm`, `verso`, `extensions`, `audible` and `System Volume Information`. Files can change them too. A wrong tap can break an app.
- **Cause, read:** `fs.list` hides only `system`, `koreader`, `kmc`, `libkh` and `inktop`. `fs.allowed` only asks whether a path is on the drive and has no link in it. `files.lua` and `gallery.lua` each start
  their own `mv`, `cp` and `rm`.
- **One shared function** for every move, copy, rename, delete, new folder and paste, used by Files, Gallery and Browser. It refuses at the moment of the action, not only by hiding. Both ends count: what is
  changed and where it goes. A folder also counts with all that is in it.
- **A list of what is allowed, not of what is forbidden,** so an app nobody has heard of is safe too:
  - `books`, `documents`, `pictures` and Wallpapers, with what is in them;
  - `screenshot*.png` in the top folder: may be moved or deleted;
  - folders made with New folder in Files, remembered in Inktop's own `state` folder, kept by updates. When one is renamed or moved in Files, the list follows. A folder in the list that is gone is dropped,
    so that a later app with the same name is not allowed by accident.
- **Protected inside `documents`:** every `.sh` file, because it is an app's entry in the library, `dictionaries`, `.sdr` folders, and Amazon's own folders.
  - When a book is moved, renamed or deleted, its `.sdr` folder goes along with it. That is the one exception.
- The allowed top folders themselves cannot be renamed, moved or deleted.
- **Move and Copy** list only allowed places. **Files** hides protected places. A switch **Show system files** in the menu of the top folder shows them with a lock: look only. There is no "unlock anyway".
- Actions such as Zip, Unzip and Save from link follow the same rule: not offered where they would write into a protected place. The owner's own actions run as they are.
- **Show in Gallery** only reads, so it stays possible for a folder that is not allowed, as long as round 1 does not rule it out. Its pictures can then be looked at, but not deleted, moved or renamed.
- **Not covered:** Terminal, Remote and a computer on the cable. Say so in About Inktop.
- **Known consequence:** a folder that somebody copies to the top of the drive with a computer is protected. Its place is inside `books`, `documents` or `pictures`; the message says so.
- **Test** with a pretended drive that has all of these and an unknown app's folder: every action, both ends, from Files, Gallery and Browser; a changed name such as `Books` or `pictures/../kterm`; a link; a
  book with its `.sdr`; a damaged or missing list, which allows less and never more.

### 3. Typing is slow
- **Seen by the owner** on every keyboard. **Read:** for each letter our page is drawn on three times: the key inverted, the text line, the key back. `window:invert` waits for the X server both times, and
  `window:change` builds the whole page again in memory.
- **Seen in the Kindle's log:** a tap's press and release often arrive only 0.1 to 15 ms apart, so the press is probably held back. A second finger comes as button 2, so with two thumbs a letter can be lost.
- **Measure first:** a log of one key press, switched on only for a test: the touch, the action, the drawing done. The owner types the same word before and after.
- **Then, in this order, measuring after each:**
  1. Change only the text line, do not build the page again.
  2. Draw only the new letter and the cursor. When the text moves because it is too long, the line.
  3. No inverting of the whole key. At most a small mark.
  4. Letters that come quickly are drawn together.
  5. No waiting for the X server.
- **A separate step that can be left out if it fails:** while our keyboard is open, also read the touch device itself, without taking it away from the others. Then the press and a second thumb are seen at once. The
  device comes from the device settings. No letter may count twice. It lets go when the keyboard closes, the page ends or crashes, or the Kindle sleeps.
- A quicker refresh mode only if the driver really offers one.
- Not ours: kTerm's keyboard, and those of the readers and Amazon.
- **Test:** 20 letters as fast as possible, two overlapping touches, Delete held and tapped, Shift, a text longer than the line, closing while a finger is down.

### 4. Messages stand below the title
- **Seen:** after deleting, "Deleted ..." takes the place of the title Gallery and stays until the Gallery is opened again. **Cause, read:** `gallery.lua` uses `note or "Gallery"` as title.
- **Rule:** the title never changes. A message stands on its own small line below it. Room for the line is always kept, so nothing jumps. It goes at the next tap or after about 4 seconds, without drawing the whole page.
- While pictures are selected, "3 selected" also stands on that line.
- Look for the same fault in Files, Browser, System and saved commands. An error that needs an answer stays a page of its own.

### 5. Rotate with a preview
- **Seen:** Rotate turns once to the right and saves a copy at once. Two turns make two copies.
- **Rule:** Rotate opens a page with the picture and **Turn left**, **Turn right**, **Cancel** and **Save copy**. Turns happen only on the screen, as often as wanted. Save copy makes one copy, turned as shown. The
  original stays. Back at the start, Save copy is grey and does nothing. Cancel saves nothing.
- **Test:** all four positions, five turns to the right, left then right, a photo with a rotation in its own data, a full drive.

### 6. Screenshots
- **Seen:** touching two opposite corners does nothing, on the home and in apps. In the log such touches came as button 1 and button 2, and no screenshot was started.
- **Tested once on the Kindle:** `screenshot -f <file>` saves the whole screen as a PNG in 1.6 s.
- **Rule:** System gets **Screenshot in 5 seconds**. System closes, the counting goes on outside the page, and it works over any app. It saves `/mnt/us/screenshot_<date and time>.png`, which the Gallery shows. No
  message and no flash inside the picture. A second tap while it counts starts it again, never two.
- While the Kindle is locked or a computer has the drive, nothing is saved, and System says so the next time it opens.
- **To test on the Kindle:** over the home, Verso, kTerm and Amazon's home.
- **After that, only if a test shows the places of both fingers reliably:** two opposite corners in our own pages.

### 7. The weather on the home keeps one size
- **Owner:** the small size is right. **Rule:** always the small sizes in `weather-view.lua`: degrees 96, picture 96, words 34, with or without the line "Updated". A tap shows and hides only that line.
  Nothing changes size or moves.

### 8. The Gallery's icon is a hanging frame
- Chosen by the owner. The drawing is in [design/icons/gallery.svg](design/icons/gallery.svg), already replaced by the planning chat. The home's tile and the title of every Gallery page use this one file.
- **Test:** it looks right in the tile and in the title, light, dark and tapped. Whatever still draws the old one is gone.

### 9. The clock is too close to the status bar
- **Rule:** a clear gap of about 24 px at 1072 px wide between the status bar and the real top of the digits, in all four clock styles. Measure the drawn digits, not the font's line. Date and weather move with the
  clock and stay lined up with it.
- The grid does not move. The **Done** button of moving tiles must not cover the weather's lowest line. If something does not fit, say so in the log and do not move the grid.

### 10. "Arrange icons" is called "Screen layout"
- **Owner:** the row Arrange icons in System gets the name **Screen layout**. So that they match, Reset icon layout becomes **Reset screen layout** (planning chat).
- Only the names change, also in messages and tests. Both do the same as before.

### 11. A faint grid stays after moving tiles
- **Seen by the owner** after Done, with round 1 on the Kindle: the outlines go away, but a light trace of them stays on the screen. Holding and dragging itself works.
- **Likely cause, from the code:** the end of moving (`grid:finish`, then `ended` in `home.lua`) draws the whole page again. On e-ink that is not enough: a normal update leaves traces of the fast black and
  white drawing. Only a full refresh of the glass, which flashes once, removes them. We have none in `ui.lua`.
- **Seen by the owner:** locking and unlocking the Kindle removes the trace. So it is only on the glass, not in our picture, and a full refresh is the right remedy.
- **Rule:** when moving ends, one full refresh of the whole home, after the page has been drawn. Once, for every way it can end while the home is in front: Done, 30 s without a touch, or a place that could not be saved.
  Never while dragging. When another app has come to the front, not over it: once, when the home is back.
- It is one function in `ui.lua`, for later uses too, with the way to do it in the device settings. Ways to try, none tried on the Kindle by us yet: the screen driver's full update
  without changing the picture, or Amazon's `eips`. It must work in light and dark mode and draw nothing of its own.
- **Laptop test:** it is asked for exactly once, after the last drawing, and not during a drag. **Only the Kindle can show** that the trace is gone. A small check in `tests/kindle/` lets the owner compare the ways.

## Round 3, from the owner's test on 2026-12-28

### 1. Dark mode: pictures as they are, everything else dark
This replaces the cause and the setting in round 2, point 1. Its rules stay.
- **Owner's rule:** pictures (wallpaper, Gallery, opened pictures) always look exactly as they are. Everything else is dark: tiles, icons, names, pages, bars, widgets. Clock, date and weather are white, and black only
  on a very light wallpaper.
- **Seen by the owner:** the wallpaper as a negative, white tiles, a black clock, the same after unlocking. In the Gallery small pictures are right and opened ones are negatives, with a white bar.
- **Cause, measured on the Kindle on 2026-12-28 in dark mode, off screen:**
  - The display turns round everything in the screen memory, pictures too. The sentence "pictures are not inverted" in round 2 was wrong; it came from one screenshot.
  - Copying a pixmap **with cairo** (`gdk_cairo_set_source_pixmap`, then fill or paint) also turns the greys round when the pixmap copied from is about 62 px square or larger: 204 arrives as 51. A 40 px one arrives
    unchanged. For a large pixmap this also happens when only a small part is copied.
  - Copying **with GDK** (`gdk_draw_drawable`) never did, from 40 x 40 to 1072 x 1448. Neither did `gdk_draw_gray_image`, nor large shapes filled or drawn in one colour.
  - Our home copies twice: the wallpaper into the kept page (`painter:picture`), then the kept page to the window (`window:show_area`). So the wallpaper is turned twice and the tiles once, and the display turns both once more.
    Read inside the X server and in the screen memory, this is exactly what was there.
  - Not known: why the Gallery's list looked right although it is also a kept page, and whether light mode ever does this. The fix does not depend on either, because it leaves out the copy that turns.
- **Tried on the Kindle on 2026-12-28, dark mode, in a visible window** with a temporary test page: with the fix, every measured point of a home-like page, an opened picture and a list was right in the screen memory. The
  same home drawn the present way had them all turned round. The owner saw the opened picture and the list look right. Light mode is still to be looked at.
- **Fix for the copying, in `ui.lua` and `device.conf`** (the clock's rule below is in `paper.lua`):
  1. Both cairo copies become `gdk_draw_drawable`. No cairo copy of a pixmap stays anywhere. GDK does not know cairo's clip, so the area to draw and the item's own area must be given to it, or a small redraw
     paints over its neighbours.
  2. `DISPLAY_INVERTS_PICTURES=yes` for this model, with a corrected comment. Pictures are then handed over the other way round in dark mode, which `pixmap_of` already does. Its `gsub` with a function for each of 1.5 million
     pixels is slow: turn the bytes in a plain loop over memory. Measure a switch of the mode.
  3. The small and the opened pictures of the Gallery, Files, Browser, the clock previews and the dashboard preview use the same two functions and need nothing of their own.
- **Pictures, the same in both modes:** wallpaper, Gallery list, opened picture, Rotate's preview, Find wallpapers, pictures in Files and Browser, clock previews, dashboard preview, and whatever else uses
  `painter:picture`.
- **Dark in dark mode:** pages, bars, tiles, icons, names, popups and the keyboard. The thin border stays.
- **Clock, date and weather in dark mode:** white, and black only on a very light wallpaper: fewer than 4 % of the points behind them are darker than 140 of 255, as `paper.look` measures now. On a mixed picture
  they are white with the black edge, also when it is mostly light. In light mode the present rule stays. Without a wallpaper they are white on black. The role is chosen from what the eye should see, because the
  display turns roles round.
- **When it must hold:** at the start, after unlocking, after closing an app, after a popup, after a small part was redrawn, and when the mode is switched with the home or any other page open.
- **Tests:**
  - The pretended display does what was measured: it turns round the whole screen, and every cairo copy from a pixmap of 62 px or more. With the old code this test must first fail the way the owner saw it.
  - Every kind of picture above, in both modes: the same greys reach the eye. Every kind of dark part above: dark.
  - The clock's colour on a very light, a mostly light, a dark and no wallpaper, in both modes.
  - Each moment in "When it must hold", and a small redraw next to a picture that changes nothing outside its area.
- **To test on the Kindle:** the same list, by eye.

### 2. Opened pictures leave a white bar and a shadow
- **Seen by the owner:** a white bar while a picture is open and on the list after Back, and a faint shadow of the picture after leaving it.
- **The bar** is at the place of the line "Loading ...", and probably has the same cause as point 1. Even so: the line and its background are gone when the picture appears. Nothing of it stays on the picture's page,
  after Previous and Next, or on the list after Back. Leaving a picture draws the whole page again, not only the parts that differ. The same in Files.
- **The shadow** is normal for e-ink and goes with a full refresh, `ui.full_refresh`, which flashes once. **Owner, later on 2026-12-28:** the Gallery needs it on every change of screen. This replaces the shorter
  list that stood here.
  - Once after every change to another page of the Gallery: a picture opened from the list, Next, Previous, Back, another page of the list, the menu, Rotate, Find wallpapers, a question, a result.
  - After the last drawing of the new page. Never while it loads: when something still loads, it waits for the picture. With quick taps only for the last page.
  - Not for small changes on the same page: a small picture that arrives, a tick while selecting, a message that comes or goes, a letter typed. Not over another app.
- **Test:** in both modes, open, Next, Previous, Back, menu, Rotate: no point of the bar is left on any page. The full refreshes are counted: one for each change of screen, after the last drawing, none while loading.
  Only the Kindle can show that the shadow is gone.

### 3. The script that makes our pictures of the pages is out of date
- `tests/pictures.py` stops in three places since round 2: in `shot_system`, because System has two pages of rows now; in `shot_files`, because `notes.txt` in the top folder is hidden now; and in `shot_gallery`.
- **Rule:** it follows the pages as they are, and in dark mode it saves what the eye sees. No page is changed for it.
- **Test:** it runs through for every page, in both modes.

### 4. New icons
- **Owner:** the icons looked too plain. New ones were chosen from drawn sheets on 2026-12-28, for all 24 that Inktop uses.
- **The files:** [design/icons](design/icons), 24 SVG files with the names the code uses. They are the owner's choice: change no line in them. If `folder.svg` is not there, the set has not arrived: build points 1 to 3,
  leave this point out and say so.

  | Where | Files |
  | --- | --- |
  | Home tiles and page titles | `read`, `browser`, `files`, `gallery`, `kindle-home`, `terminal`, `remote`, `system`, `settings` |
  | Saved commands | `commands` |
  | Files | `folder`, `file`, `file-text`, `file-image`, `file-archive`, `file-book`, `lock` |
  | Weather | `weather-clear`, `weather-partly-cloudy`, `weather-cloudy`, `weather-fog`, `weather-rain`, `weather-snow`, `weather-thunder` |

- **`docs/design/icons` is the only place.** `kindle/inktop/icons` has nine older drawings: `files`, `folder`, `file`, `file-text`, `file-image`, `file-archive`, `file-book`, `lock` and `commands`. The installer
  takes those first, so also an old Files icon that differs from the design. They go, and the installer takes all 24 from `docs/design/icons`. What is on the Kindle afterwards is the same file, byte for byte.
- All 24 load with `lib/icons.lua` as it is. Same places and sizes as now.
- Icons are not pictures: in dark mode they turn white with the text, as in point 1.
- Small signs drawn in the code itself, such as the ticks, stay. If another icon is found that is not among the 24, leave it and list it.
- **Test:** the installed icons are compared with `docs/design/icons`, for a first install and for an update over the old ones; every icon the code or an app file names is there; `icons.lua` reads all 24.
- **Pictures at the end**, light and dark: the home, with a tapped tile too, Files with every kind of file, saved commands, all seven kinds of weather.
- **To test on the Kindle:** the same pages, by eye.

### 5. Rotate: what was there before stays
Added later on 2026-12-28, after the build had started.
- **Seen by the owner** in Rotate, with round 2 on the Kindle: a white background under the picture gets stuck and is still there after closing. The bar of "Loading..." stays, and so does the shadow of the picture as it stood before the turn.
- **Cause, not proven:** probably that of points 1 and 2. A turned picture also has another shape, so parts of the page that the old one covered are free afterwards.
- **Rule:** after each turn the whole area between the title and the bottom bar is drawn again: page colour first, then the picture. Nothing of the old position, the white background or "Loading..." is left. After Cancel and
  Save copy the next page is drawn whole.
- One full refresh after each turn, when the turned picture has been drawn. With quick taps only for the last position. One after leaving Rotate, as in point 2.
- **Test:** a wide and a tall picture, all four positions, quick taps, Cancel and Save copy, in both modes: outside the picture there is only the page colour, and the next page has nothing of Rotate.

### 6. A shadow of the Kindle's home stays on ours
Added later on 2026-12-28, after the build had started.
- **Seen by the owner:** when our home is started from the Kindle's home, a shadow of that one stays.
- **Rule:** one full refresh when our home has come to the front to stay, after its last drawing: at the start, and each time it comes back after the Kindle's home or an app. `home.lua` has this already for moving tiles
  (`traces`, `clean_glass`).
- Only when `front.lua` says that the page is in front to stay, because the Kindle's home can cover it once more. One flash for one return, not several (round 1, point 4). None after unlocking, because the lock picture
  cleans the glass, none when a popup closes, and never over an app.
- **Test:** the start from the library, back from the Kindle's home, from an app and from a reader, with the Kindle's home covering the page once more: one full refresh each, after the last drawing. None after unlocking.

**Installed on the Kindle on 2026-12-28 and tried by the owner: all works.**

## Round 4, from the owner's wish on 2026-12-28

### 1. A Home button on our pages
- **Owner's wish:** from inside an app, reach the home without tapping Back again and again.
- **What:** a house icon at the far right of the title line, just below the status bar. The drawing is `docs/design/icons/kindle-home.svg`, unchanged. Same place and same size on every page.
- **Where:** every page of Files, Gallery, Browser, System with its subpages, saved commands, the dashboard preview and Remote's page. Not on our home, and not in popups.
- **Tap area:** at least 80 x 80 px at 1072 px wide.
- **One tap** closes the program and our home shows, from any depth. It cleans up in the same way as Close. Remote stays on.
- Back, Close and Cancel stay as they are.
- **Room in the title line:** the Gallery's button "No wallpaper" moves to the left of the icon. A long title is cut before it.
- **On a full-screen picture** the icon shows only together with the buttons.
- **Typed text that is not saved:** it asks first.
- **Hidden** while something is copied, moved, deleted, zipped or saved.
- One full refresh when the home is back, as in round 3, point 6. Not a second one.
- **Why not in the status bar:** that is Amazon's, and patching it is ruled out.
- **Tests,** in light and dark mode:
  - The icon is on every page named above, at the same place and size, with its tap area. It is not on the home and not in popups.
  - One tap from the first page and from the deepest page of each program: the program has ended, nothing of it is left running, and the home shows with one full refresh. After Remote's page, Remote is still on.
  - Back, Close and Cancel do what they did before.
  - "No wallpaper" and a long title do not touch the icon.
  - A full-screen picture with and without the buttons.
  - Typed text that is not saved: it asks. Staying keeps the text, leaving goes to the home.
  - While something is copied, moved, deleted, zipped or saved, the icon is not there, and a tap at its place does nothing.
- **To test on the Kindle:** the same pages, by eye and finger.

## Hotfix: the power button does not lock while Remote is on
Comes before everything else (owner, 2026-12-28). Only this, nothing beside it.
- **Seen by the owner:** a short press of the power button does nothing.
- **Cause, from the Kindle's log on 2026-12-28:** Remote sets `preventScreenSaver` of `com.lab126.powerd` to 1. `powerd` then writes "Prevent screen saver set.  Ignoring power button".
- **Rule:** with Remote on, the Kindle does not fall asleep by itself, and a short press locks it as always. Locking turns Remote off in the usual way, and its page then gives the reason "The Kindle was locked."
- **Way, to be proven on the Kindle:** `connect.sh` leaves `preventScreenSaver` alone. The monitor sets `touchScreenSaverTimeout` of `com.lab126.powerd` to 1 about once a minute, which should start the Kindle's own
  waiting time anew. The property is there on this firmware and can only be written; what it does here has not been tried. If the monitor dies, the Kindle sleeps as normal.
- If writing it fails, `preventScreenSaver` is used as before, and Remote's page says "The power button does not lock the Kindle while Remote is on". However Remote ends, it is back to its old value.
- The monitor looks at `state` of `powerd` in its round. Locked means: turn off. It must not write `touchScreenSaverTimeout` then, so that it never wakes the Kindle.
- If an older Remote left `sleep-before` behind, its value is still put back.
- **Laptop tests:** `preventScreenSaver` is not set to 1 unless the other property is refused; the waiting time is started anew while Remote is on and not after it; locking ends Remote with that reason, with no firewall rule or process left; the
  2 hours and the 30 minutes work as before. Run only the tests of Remote.
- **To test on the Kindle:** Remote on, a press locks, unlocking shows the page or home as before, Remote is off. Remote on and untouched for 15 minutes: still awake and reachable.
- **Until then:** turn Remote off, and the button works.

**Result on the Kindle, 2026-12-28:** with Remote on, the power button locks, and Remote turns off with "The Kindle was locked." Writing the timer is accepted. **Not tried yet:** 15 minutes untouched, still awake and reachable.

## Open points for the Draw build
Small things from 2026-12-28, to be done together with [Draw](draw.md).
- **A warning in the Kindle's log at every check:** `is_locked` in `connect.sh` asks for `state` with `lipc-get-prop` and no type, and `powerd` then writes "Property found but with a differnt type", about 64 times a minute while Remote is on. With `-s` it does not, tried once on the
  Kindle. So: `lipc-get-prop -s com.lab126.powerd state`. The stand-in for `lipc-get-prop` in the tests must accept `-s`.
- **Uninstall misses the test page:** add "Draw Test" to the list in `old_items` in `laptop/parts.sh`.
- **The touch screen's name is known now:** it is `goodix-ts`, event2, read on the Kindle. The value in `device.conf` is right; its comment still says "Not seen on the Kindle yet".

## Round 5, Draw, Gallery and Remote, 2027-01-02
Built on the laptop, not yet on the Kindle.
- **Draw left a white strip:** the top 189 pixels of a sheet lay under the bars and were empty in the saved picture. A new drawing now has the size of the page below Draw's bar, see [Draw](draw.md#the-page).
- **Full canvas** no longer tries to hide the status bar.
- **Gallery:** with two or more headings the third row moved to the next page. Every page but the last now has three rows, see [Files](files.md#gallery).
- **Crop**, new in Draw and in the Gallery.
- **Dragging a shape could leave a few dark pixels in the drawing,** and Undo did not take them away. The thin outline was erased in squares of 48 pixels, and a square of which a line only cut off a corner was missed. Now every square that it touches counts. This was also why the Undo checks of Box and Oval failed now and then.
- **Remote turned off as soon as the Wi-Fi was lost.** It now waits up to 3 minutes, see [Remote](connect.md#on-the-kindle).
- **To test on the Kindle:** how the frame follows the finger and how the glass looks while it is dragged; Save without the strip; three rows; Wi-Fi off and on again in the Kindle's own settings with Remote on.

## Later rounds
New faults are added here by the planning chat.
- **A Home button on Amazon's own pages:** a small window of ours above the status bar could be tried with a test page on the Kindle. Untested. kTerm and the readers hide the status bar, so it would not help there.
- **Screenshot in 5 seconds does not work,** seen by the owner on 2026-12-28 with round 2 on the Kindle. The owner can wait. Not looked into yet: what exactly happens, and what stands in the file `problem`.
