# Home screen

Layout from the planning chat, 2026-12-26. It replaces the earlier "few icons near the bottom".
How it is built, part by part: [home-plan.md](home-plan.md).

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
- Icons four in a row, on white tiles with black outlines, over a full-screen grey wallpaper. The whole block is centred on the
  screen, both ways (owner, 2026-12-26).
- At 1072x1448, tiles are 222x214 px with 24 px between them, a 56 px side margin, 18 px corners, a 3 px border, and the name inside in
  bold 29. Sizes scale from the real screen. A row that is not full is
  centred too. The block is centred on the whole 1072x1448 screen, status bar included, not on the page below it.
- Three rows, 12 icons, fit below the clock and weather. More than 12 go to a second page.
- First icons, in this order: Read (KOReader), Browser (Amazon's), Terminal (kTerm), Remote, System, Settings (Amazon's),
  Kindle home. Files comes next and fills the second row.
- Each app has one small file in `/mnt/us/inktop/apps/` (name, picture, command, order, a file that must exist). An app is added with
  one file and no change to the home's code.
- No dead icons or buttons: Files, Tasks, All apps and Wallpaper appear only when they work.
- One wallpaper, from `/mnt/us/inktop/wallpapers/` on the Kindle. The picker comes with [Files](files.md).
- A wallpaper is scaled to the screen's width and cropped from the top: the top stays and the bottom is cut.
- Clock and weather stand straight on the wallpaper when the area behind them is light enough. Otherwise they get a white panel with
  the tiles' outline. The home chooses this by itself, from the picture as shown on the screen. In dark mode the text is white, so there a light
  picture needs the panel.
- On the laptop, wallpapers are in `wallpapers/` in the project folder. Git ignores it, so a fresh clone has none, and pictures
  never go in the repository. The home must look right without a wallpaper, on a plain background.
- **Remote** opens Remote's page. See [connect](connect.md).
- **Weather** at the top right: now, and today's lowest and highest. See [below](#weather).
- **System** shows battery, storage, memory and running programs. It only reads.
- The look is the owner's own, not Inkwell's.

## Behaviour
- Follows the Kindle's light or dark mode. The wallpaper must not turn into a negative. See [ui](ui.md#light-and-dark).
- A tapped tile inverts straight away. Redraw only what changed. No animations.
- Tapping **Inktop** in the library opens it. From then on it is in place of Amazon's home until the next restart. Amazon's home
  stays installed and running behind it.
- **Kindle home** opens Amazon's and pauses the takeover until Inktop is tapped again.
- If our home crashes twice in a short time, it stops taking over and Amazon's home stays.
- A file named `DESKTOP_OFF` at the top of the Kindle's drive skips our home.
- It draws nothing unless it is in front, or its clock could appear on top of a book or the lock screen.
- KOReader opens Amazon's home when it exits, so ours must handle that (see `device.md`).

## Takeover test
A plain window as a stand-in for the home. To find out on the Kindle:
- Can it come back to the front by itself when KOReader, the browser, kTerm or Settings closes, when Amazon's home opens, and after
  sleep?
- How fast, and does Amazon's home flash first? Which event tells us?
- Can the owner go to Amazon's library on purpose without our window jumping back?
- How much memory is available with it left open?

## Weather
Proposed, not tried on the Kindle.
- From [Open-Meteo](https://open-meteo.com/en/terms): no account or key, for non-commercial use, under 10,000 requests a day. Its data
  is CC BY 4.0, so it is credited in the app (System page) and in [credits](credits.md).
- The owner sets the place once in a settings file on the Kindle, never in git. The coordinates are rounded before they are sent.
- Fetched when the home shows and the last result is over an hour old, and only if Wi-Fi is already on. It never turns Wi-Fi on or
  wakes the Kindle.
- Offline, the last result stays with its time. After 12 hours it is hidden.
- Shown with a picture from `docs/design/icons/` and a word. Tapping it asks again, under the same rules.
- To check: a secure download on the Kindle. Certificates are always checked.
