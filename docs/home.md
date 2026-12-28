# Home screen

Layout from the planning chat, 2026-12-26. It replaces the earlier "few icons near the bottom".
The first version was built on 2026-12-27 and opened on the Kindle the same day. Coming back after an app is not reliable there yet; see
[version-2-plan.md](version-2-plan.md).
How it is built, part by part: [home-plan.md](home-plan.md).

## Version 2, from the owner's test on 2026-12-27
Where this differs from the rest of this page, this counts: the rest describes the first version. Built and tested on a laptop on 2026-12-27, not yet tried on the Kindle.
- Nine tiles, in this order at first: **Read, Browser, Files, Gallery, Terminal, Remote, System, Settings, Kindle.** "Kindle" is the tile Kindle home; the long
  name does not fit a small tile.
- They stand on a [grid](#the-grid) of six small squares across, and the owner can move them.
- **Only the drawings and the tile size change** (owner). Clock, date, weather, wallpaper, fonts and the separate white tiles stay as they are.
  The drawings: [ui](ui.md#home-icons).
- **No box behind the clock, date or weather, in light or dark mode** (owner). They stand straight on the wallpaper. This replaces the white panel below.
  - Light mode: the picture as it is. The text is black, or white on a dark picture, each side for itself. Only where the picture is mixed, a thin edge
    in the opposite colour around the letters keeps them readable.
- **In dark mode the theme goes dark and pictures stay as they are** (owner, after testing on 2026-12-27; it replaces the darkened wallpaper).
  - The wallpaper looks exactly the same in both modes: not a negative, not darkened.
  - Clock, date and weather are white or black by the picture behind them, as in light mode. Tiles are black with a white border, white icons and white names.
  - Without a wallpaper the page is black, and clock, date and weather are white.
- **Weather** (owner): "Updated 11:11" is hidden. A tap on the weather shows it, the next tap hides it, and it also hides when the home is left.
  - A tap does not flash: no inverting and no full refresh. Only the weather's own area is redrawn.
  - Always the small size (owner, after testing): degrees and picture 96, words 34, with the line or without. Nothing changes size or moves on a tap.
  - The tap that shows it also asks for new weather, quietly, if the last one is over 30 minutes old and Wi-Fi is on. The new values replace the old without a flash.
  - Old weather can be seen without a tap: over 3 hours old, a small "from 08:11" stands there in place of the hidden line. After 12 hours it is hidden, as before, and a small
    "No new weather" stands there.
- Web, Wallpaper and Commands leave the home: see [browser](browser.md), [files](files.md#gallery) and System below.
- **One full refresh when the home comes back** (owner, 2026-12-28), so that no shadow of what was there before stays: at the start, and after the Kindle's home, an app or a reader. It comes when the home is in
  front to stay, after its last drawing, once for each return. If the Kindle's home covers it again after that, the next return flashes again.
  - None after unlocking, because the lock picture has cleaned the glass, none when a popup closes, and never over an app.

### The grid
Asked for by the owner on 2026-12-27: small square tiles, six across, as many rows as fit, moved by dragging as on a phone, to suit the wallpaper. This replaces
four in a row and the centred block. Numbers by the planning chat, for 1072x1448; all are worked out from the screen's size in one place.
- Six columns, 56 px from the sides, tiles of 144x144 px, 19.2 px apart. The first row starts at y 400, below clock and weather. Here six rows fit, 36 cells;
  other models get as many as fit.
- In a tile: the drawing 74 px, the name below it in bold 24 on one line, corner 16, border 3. A name that does not fit is cut.
- Start layout: third row Read, Browser, Files, Gallery, Terminal, Remote; fourth row from the left System, Settings, Kindle. Any cell may stay empty.

**Moving a tile**
- Holding a tile for about 0.6 s starts it. The tile gets a thick border, empty cells get dashed outlines, and a **Done** button appears under the weather. No
  app opens while moving, and a normal tap stays as fast as now.
- Drag: the tile itself is not moved along, the screen is too slow for that. The thick outline jumps from cell to cell with the finger, in a fast black and
  white refresh of only the cells that change. The tile is drawn once, in its new cell, when the finger lifts.
- On another tile, the two swap. Lifting outside the grid cancels.
- Without dragging: tap a tile, then tap a cell.
- Done, or 30 s without a touch, ends it with one full refresh of the screen, so that no trace of the grid stays. The clock never draws over a drag.
- Each drop is saved at once in `settings.conf`, as a cell for each app. It survives updates and restarts.
- A new app takes the first free cell, a removed app frees its cell. A bad or doubled position falls back to the first free cell, so two apps never share one.
- System gets the rows **Screen layout**, to move tiles without holding one, and **Reset screen layout**, which asks first.
- More than fit: a second page, as now. Moving between pages comes later.

**Closing an app always leads back to Inktop** (owner). There is no switch for it:
- Once Inktop has been opened, it comes back after every app, until the tile **Kindle** is tapped or the Kindle restarts.
- Kindle home shows Amazon's home and leaves it alone until Inktop is tapped again.
- The library item **Inktop Takeover** and the `takeover` setting go away. An old settings file that still has the line, on or off, does no harm.
- After a crash the home starts again, and gives up after two crashes in ten minutes, which leaves Amazon's home. `DESKTOP_OFF` is also checked before that
  restart.
- Emergency ways back stay: Kindle home, `DESKTOP_OFF`, and a restart. Starting at power-on is still a later step.

**System** shows battery, free memory and free space at the top, then these rows. What else it shows today moves to About Inktop.

| Row | Does |
| --- | --- |
| Clock | See below |
| Weather place | See below |
| Reader | KOReader or Verso, when both are installed |
| Dashboard | The preview |
| Commands | The saved commands |
| Screen layout | Opens the home with the outlines and Done, to move tiles without holding one |
| Reset screen layout | Back to the start layout, asks first |
| About Inktop | Version, Wi-Fi, largest programs, credits |

**Clock** (owner): four looks to choose from, changed only in System. The home and the [dashboard](dashboard.md) use the same clock and the same choice.
The owner wants all four as options, with Bold as the default. Sizes are for a 1072 px wide screen and scale with it.

| Style | Look |
| --- | --- |
| Bold | Today's large bold digits, the date below. The default |
| Dots | Digits of 5 by 7 round dots, 17 px from dot to dot, dot radius about 7, one empty column between characters, no line through the zero. The date below |
| Dial | 220 px across, no ring, no second hand. Twelve marks with their outer ends on the edge: 18 px long and 9 wide at 12, 3, 6 and 9, the others 10 long and 4 wide. Hour hand 52 long and 11 wide, minute hand 80 long and 7 wide, round ends, a small centre dot. The weekday in bold and the date stand to the right of the dial |
| Classic | Digits in DM Serif Display, 168 px high, letter spacing -2. The date below |

- Nothing else on the home moves, and the weather keeps its room. Between the status bar and the top of the digits is a clear gap of about 24 px, in every style.
- **Previews are visible while choosing** (owner). The row opens a page with four live previews of the present time, each on the matching part of the current
  wallpaper, in the current light or dark look, drawn by the same module as the home. The chosen one is marked. A tap selects and saves at
  once; Back returns, and the home and the dashboard use it.
- `clock_style=bold`, `dots`, `dial` or `classic` in `settings.conf` holds it; an unknown word means Bold.
- Each is drawn by Inktop itself, once a minute, without a box, in the clock's text colour as above. Adding or removing a style touches only the clock's
  own file.
- If Classic's font file is missing or cannot be loaded, Bold is drawn instead, never another font by accident.

**Weather place:** no location sensor was found on this Kindle, so the owner chooses a city once.
- Type a name, pick from the list of matches with region and country, done. The names come from Open-Meteo's place search, the same service as the weather.
- Only the typed name is sent, and only on a tap. The place is rounded to one decimal and kept only on the Kindle.
- It can be changed or cleared at any time. An update keeps it.
- Without a place, the weather's spot on the home says "Set weather place" and opens this.

### Books folder
Decided by the owner on 2026-12-27: every reader uses `/mnt/us/books`, so switching readers needs no copying. KOReader on this Kindle already opens there. Verso gets it as its
library folder in its first setup. Amazon's reader shows only what is in `documents`.

### Reading progress between readers
Wanted by the owner on 2026-12-27. Read in KOReader's code and in Verso 0.6.8's guide and public documents; nothing tried yet.

| | KOReader to Verso | Verso to KOReader |
| --- | --- | --- |
| Position | Built in: Verso offers KOReader's newer place when a book is opened | Through progress sync, which both have |
| Highlights, notes, bookmarks | Built in: KOReader import, safe to repeat | Nothing found. Verso only writes them out as a text file |
| Finished | Built in, with the import | Not found |

- Both store a PDF's page, and for an EPUB the same kind of place in the text (XPointer) with a percentage. So a PDF page should carry over exactly. An EPUB should land
  at the same place or close to it, because the two may read a book's text slightly differently.
- Both recognise a book by its content in the same way, so the shared folder is enough, and a new file name does no harm.
- KOReader keeps it in a `.sdr` folder beside the book: `percent_finished`, `last_page` or `last_xpointer`, `annotations`, `summary`.
- Verso keeps it in `verso/data/`: one JSON file for each book in `books/`, highlights in `annotations/`.
- **Way for Verso to KOReader:** a small sync server of ours on the Kindle itself, reachable only from the Kindle, and running only while a reader is open. Both readers let the owner
  enter an own server address. To test: whether both sync with it while Wi-Fi is off. The public sync server works too, but sends the reading positions to somebody else.
- Never write into the other reader's own files. A mistake there costs highlights.

Faults found while testing: see [fixes](fixes.md).

## First version
```
+--------------------------------+
| Amazon status bar              |
| 13:47                24° Sunny |
| Saturday, 26 Dec     18° / 27° |
|                                |
|                                |
| [Read] [Browser][Term.][Remote]|
|   [System][Settings][Kindle]   |
|                                |
|                                |
|                                |
+--------------------------------+
```

Details below are set by the planning chat; the owner can change them.

- Amazon's status bar on top. Large clock and date on the left, built as a reusable piece
  that the lock-screen [dashboard](dashboard.md) shares.
- (First version, down to the list of first icons; version 2 has [the grid](#the-grid).) Icons four in a row, on white tiles with black outlines, over a full-screen grey wallpaper. The whole block is centred on the
  screen, both ways (owner, 2026-12-26).
- At 1072x1448, tiles are 222x214 px with 24 px between them, a 56 px side margin, 18 px corners, a 3 px border, and the name inside in
  bold 29. Sizes scale from the real screen. A row that is not full is
  centred too. The block is centred on the whole 1072x1448 screen, status bar included, not on the page below it.
- Three rows, 12 icons, fit below the clock and weather. More than 12 go to a second page.
- First icons, in this order: Read (KOReader), Browser (Amazon's), Terminal (kTerm), Remote, System, Settings (Amazon's),
  Kindle home. Then, once installed: Files, Web (our [browser](browser.md)), Wallpaper, Commands. Eleven tiles fit on one page.
- Each app has one small file in `/mnt/us/inktop/apps/` (name, picture, command, order, a file that must exist). An app is added with
  one file and no change to the home's code.
- No dead icons or buttons: Files, Tasks, All apps and Wallpaper appear only when they work.
- One wallpaper, from `/mnt/us/inktop/wallpapers/` on the Kindle. The picker comes with [Files](files.md).
- A wallpaper is scaled to the screen's width and cropped from the top: the top stays and the bottom is cut.
- Clock and weather stand straight on the wallpaper when the area behind them is light enough. Otherwise they get a white panel with
  the tiles' outline (first version; version 2 has no panel). The home chooses this by itself, from the picture as shown on the screen.
- On the laptop, wallpapers are in `wallpapers/` in the project folder. Git ignores it, so a fresh clone has none, and pictures
  never go in the repository. The home must look right without a wallpaper, on a plain background.
- **Remote** opens Remote's page. See [connect](connect.md).
- **Weather** at the top right: now, and today's lowest and highest. See [below](#weather).
- **System**: see version 2 above.
- The look is the owner's own, not Inkwell's.

## Behaviour
- Follows the Kindle's light or dark mode. The wallpaper looks the same in both. See [ui](ui.md#light-and-dark).
- A tapped tile inverts straight away. Redraw only what changed. No animations.
- (First version; version 2 has no switch.) Tapping **Inktop** in the library opens it. Taking the place of Amazon's home is a separate switch, the library item **Inktop
  Takeover**, off after installing. With it on, Inktop comes back after every app until the next restart. Amazon's home
  stays installed and running behind it.
- **Kindle home** opens Amazon's and leaves it in front until Inktop is tapped again.
- If our home crashes twice in a short time, it stops taking over and Amazon's home stays.
- A file named `DESKTOP_OFF` at the top of the Kindle's drive skips our home.
- It draws nothing unless it is in front, or its clock could appear on top of a book or the lock screen.
- KOReader and Verso open Amazon's home when they exit, so ours must handle that (see `device.md`).

## Takeover test
Done on the Kindle on 2026-12-26 with a plain window: it comes back by itself after the browser, Settings and KOReader, and stays away
after Kindle home. The facts are in [device.md](device.md#apps-coming-and-going-measured-in-the-takeover-test). The last version was not
tried with KOReader.

## Weather
The request works from a laptop; not tried on the Kindle.
- From [Open-Meteo](https://open-meteo.com/en/terms): no account or key, for non-commercial use, under 10,000 requests a day. Its data
  is CC BY 4.0, so it is credited in the app (System page) and in [credits](credits.md).
- The place is searched in System, Weather place, and kept in the settings file on the Kindle, never in git. The coordinates are rounded before they are sent.
- Fetched when the home shows and the last result is over an hour old, and only if Wi-Fi is already on. It never turns Wi-Fi on or
  wakes the Kindle.
- Offline, the last result stays with its time. After 12 hours it is hidden.
- Shown with a picture from `docs/design/icons/` and a word. In version 1 a tap asks again, at most once a minute; for version 2 see above. A clear night uses the sun
  picture, because no moon has been drawn.
- To check: a secure download on the Kindle. Certificates are always checked.
