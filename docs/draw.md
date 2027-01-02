# Draw

Drawing with a finger on the Kindle. The owner's idea; the design was agreed on 2026-12-28. How it looks is in the [HTML design](design/draw/draw-design.html) and under "The look".
The test page was tried on the Kindle the same day, and this doc holds what came out of it. The whole app is built in one go.
Marked "proposed": suggested by the planning chat, not objected to, still the owner's to change.

## What the test page showed
Tried by the owner on the Kindle, 2026-12-28. **The app draws the first way: finger positions from GTK, normal drawing.**

| Way | On the glass | In the log: from the touch to our drawing, middle |
| --- | --- | --- |
| 1. GTK | The smoothest and the best. Some flashing | 7 ms |
| 2. Touch screen read directly | Less flashing, less smooth | 8 ms, with longer stops |
| 3. As 2, with fast black and white | The worst: not smooth, flashing rectangles | 11 ms |

- **Less flashing** is still to be reached with way 1: join the new pieces of a moment into one small area, never send the same area twice, and send nothing extra after lifting. The Kindle shows if that is enough.
- **Clear left a faint shadow** of the old drawing. So Clear ends with one full, flashing refresh of the whole screen in 16 greys.
- Three pen sizes are not enough. The sheet must stay white in dark mode.

## The page
The sheet gets as much room as possible. Everything else is as small as a finger allows. The look, every screen in light and dark: [draw-design.html](design/draw/draw-design.html). The build copies it, it does not invent its own.

- **The status bar** is the Kindle's own and stays as it is.
- **One bar** below it, icons without names, 13 in this order: Pen, Marker, Shade, Shapes, Fill, Eraser, Grey, Recent, Undo, Redo, Zoom, More, and the house of the Home button at the far right. There is no title and no bottom bar.
- **The house** is drawn by Draw itself, in its own bar, because `ui.lua` adds it only on pages with buttons in a footer. It does the same as on every other page.
- **The sheet** fills everything below the bar, to the edges of the screen.
- A tap on a tool selects it. A second tap opens its options in a box below the bar. Grey, Recent and More open their box at once. A tap on the sheet closes the box and draws nothing.
- **Zoom** opens a small control in the lower right corner of the sheet: minus, the number, plus, Move. 100, 200, 400 %. A tap on the number goes back to 100 %. While Move is on, a finger moves the sheet and draws nothing. The control stays while the sheet is zoomed in. **The size of a tool is what you see under the finger, at every zoom.** So a stroke of size 10 drawn at 200 % is 5 on the sheet, and at 400 % it is 2.5: zoomed out again, it is thinner and still exactly in its place. That is what zoom is for: clean edges and small details. It holds for Pen, Marker, Shade with its Spread, the edge of Shapes, and the Spot eraser. Strokes keep their exact points and width, also below one pixel, and are drawn sharp again at every zoom.
- **More**, in three columns: Save, Clear, New / Open, Copy, Trace a photo / Crop, Full canvas, Close. Then Paper and Mirror.
- **Full canvas** hides only Draw's own bar. The sheet stays where it is, and the place of the bar is plain grey. One small button in the lower right corner brings the bar back. Drawing goes on with the tool, style, size and grey that were picked before, and the zoom stays.
- **The size of a sheet.** A new drawing is as wide as the window and as high as the window minus Draw's bar, read from the window. An empty sheet that nobody touched follows the window. The first stroke fixes the size, and the first line of the file carries it. Nothing of a new drawing lies under the bars, and its saved picture has no empty strip.
- Every drawing keeps the size in its file: on the sheet, in Save, Copy, the small pictures, Trace, Mirror and the zoom. Older drawings are 1072 x 1448. They stand with their lower edge at that of the page, so nothing has moved, and their top lies under the bars.
- **Move** reaches that hidden top, also in Full canvas. At 100 % and with the zoom control closed, the sheet stands in its usual place.
- **Crop** is a page with the whole sheet and a frame on it. Draw's bar there has Cancel, the word Crop, and Done. The box at the bottom has Free, Screen and Square, and Whole picture, which resets the frame. Screen is the shape of the Kindle's whole screen.
  - Corners and edges change the frame, the inside moves it. Outside it the picture is covered with grey. In dark mode the picture and the frame look the same as in light.
  - Only the part inside shows, can be drawn on and filled, and is in Save and the small pictures. Around it is plain grey. Nothing is enlarged.
  - No stroke is changed or lost, and a later Crop can widen it again. What is drawn while the sheet is cropped ends at the crop for good, also the copies of Mirror.
  - Undo and Redo know it, Clear keeps it, Copy takes it along. The middle of Mirror and the traced photo stay with the whole sheet.
- **Messages** stand on a small rounded strip at the lower left of the sheet, one line, in the colours of a box: "Saved in Drawings", "Not saved: ..." and the like. It goes after 4 seconds or at the next touch. "Not saved" stays until the drawing is saved. The strip never takes a touch: the
  finger draws as if it were not there.
- The tool, its options and the grey are remembered until the next time.

## Tools
| Tool | Styles | Other options |
| --- | --- | --- |
| Pen | Fineliner, Brush, Pencil, Calligraphy, Dashes | Size, Opacity |
| Marker | Flat, Round, Dry, Solid | Size, Opacity |
| Shade | Smooth, Soft edge, Grain, Spray, Fine dots, Dots, Lines, Crossed | Size, Density, Spread, Opacity |
| Shapes | Line, Arrow, Box, Round box, Oval, Triangle, Star | With, Inside, Sides. The rest comes from the tool it is drawn with |
| Fill | One | Opacity |
| Eraser | Spot, Whole line | Size, for Spot |

- **Grey** is one picker for all tools: all 16 greys and the last four used. No tool has a grey of its own.
- **Size** is a slider, not a few steps: 1 to 80 pixels, by dragging, by a tap on the line, or one pixel at a time with minus and plus. Beside it a dot in the real size, and the number. Every tool remembers its own.
- **Density** is Light, Medium or Dense: how much of the grey there is.
- **Spread** is a slider from Concentrated to Spread, for every shade but Smooth. Concentrated: all of it within the size, dense in the middle, a clear edge. Spread: the same amount scattered up to three times as wide and thinning out to the outside. For Dots, Lines and Crossed, the edge thins out.
- **Fill:** a tap fills the closed area under the finger with the picked grey, up to the lines around it. It goes a little under soft and grainy lines, so that no white rim stays, and does not run out through gaps of up to 6 pixels (proposed). It is one step for Undo, Whole line removes it, and it is kept with the area it filled, so that later changes do not move it. A fill of the empty sheet colours the whole sheet.
- **Shapes** (wanted by the owner; the list and Sides are proposed):
  - **With:** Pen, Marker or Shade. The shape is drawn in that tool's present style, size, grey, opacity, density and spread.
  - **Inside:** Empty or Filled, with the same grey and opacity.
  - **Sides:** Free or Even. Even makes a square, a circle, a regular triangle and a regular star; Line and Arrow go in steps of 15 degrees.
  - The finger drags from corner to corner. While dragging there is only a thin outline, the real shape comes after lifting. A shape smaller than 8 pixels on the glass is not drawn.
  - It is one step for Undo and one line for Whole line, and it follows Mirror. It is kept as data, so it stays sharp when zoomed in.
- **Recent** (asked for by the owner) is a list of the looks that were drawn with last, to pick one up again.
  - An entry holds everything that changes the look of a stroke: tool, style, size, grey, opacity, density and spread. Whoever adds such a setting later adds it here too. Eraser, Fill, Paper and Mirror are not in it.
  - An entry comes when a stroke or a shape was really drawn, not when options are only looked at. A shape adds the look of the tool it was drawn with. The same look is never there twice, it moves to the top. The list has 12 entries, newest first.
  - A tap selects the tool with all of it and closes the box. Grey in the bar follows. The present one is marked. The size is the number on the slider, so at another zoom the stroke has another width on the sheet, as with every tool.
  - It is kept after closing and after a restart, one list for all drawings.
- **Getting darker:**
  - Grain, Spray and Soft edge while rubbing, without lifting, up to the picked grey and never beyond it.
  - Smooth, Fine dots, Dots, Lines, Crossed and Marker only after lifting, so that an area can be filled evenly.
- **Opacity** 25, 50, 75 or 100 %. At first 50 % for Shade and 100 % for Pen, Marker and Fill (proposed).
- Soft edge gets a little grain, so that no steps show between the greys (proposed).
- Dots, Lines and Crossed follow one pattern that is fixed to the sheet, so that two strokes side by side join without a seam (proposed).

## The look
Soft, calm and minimal: an app, not a bare page of black frames. This is about the bars, boxes and buttons, never about the strokes. Pixels of the Kindle's own screen, 1072 wide. The colours are steps of the 16 greys and stand in one place in the code.

| Part | Light | Dark |
| --- | --- | --- |
| The bar | `#eeeeee` | `#222222` |
| Box of options | `#ffffff`, edge `#bbbbbb` | `#333333`, edge `#555555` |
| Buttons, tiles, the track of a slider | `#eeeeee` | `#444444` |
| Selected | `#cccccc`, bold | `#666666`, bold |
| Words and icons | `#222222` | `#eeeeee` |
| Quiet words: headings, numbers | `#666666` | `#aaaaaa` |
| **The sheet, strokes, the 16 greys, samples of strokes** | **as they are** | **exactly the same as in light** |

- **The dark colours are what the eye should see.** The Kindle turns round all that is on the screen in dark mode, so the code hands over the opposite: for `#222222` it draws `#dddddd`. The light colours alone would give other tones than this table. This is Draw's exception to "always draw with the light set" in [ui.md](ui.md#light-and-dark).
- **Edges:** 2 pixels, never thick and black. Corners round everywhere: 28 for boxes, 18 for buttons and tiles, 14 for the grey tiles. No lines between the bar and the sheet, the tone is enough. No shadows, they leave traces on this glass.
- **Room:** 20 inside a box, 12 between tiles, 16 between rows. The name of a row stands at its left, small and quiet.
- **The bar** is 88 high, about 7 millimetres. Icons 48, each with an equal share of the width, about 82. The selected tool stands on a soft rounded patch. Grey shows a circle in the picked grey with a thin ring.
- **Boxes** are below the bar, 16 from the sides, and only as high as they need to be. Rows for Shade: Style, Size, Density, Spread, Opacity.
- **Nothing to tap is lower than 68,** and a tap just beside it counts too.
- **Style:** one row of tiles with a sample of the real stroke on white, the name below. The selected one has an edge of 4 in the colour of the words.
- **Sliders:** a round track 12 high and a round knob of 44. While dragging, only the slider and its sample are drawn anew.
- **Recent box:** two columns, the newest at the top left, entries 84 high. Each has a sample of the real stroke on white, a circle in its grey, the name of the style, and below it size, density, spread and opacity as far as they apply.
- **Grey box:** 16 tiles in two rows of 8, black to white, then "Used last" with four. The selected one has a ring with a gap.

| Style | How the stroke looks |
| --- | --- |
| Fineliner | Even width, round ends |
| Brush | Starts and ends in a point, swells and thins along the way |
| Pencil | Even width, broken up by a fine paper grain |
| Calligraphy | A flat nib at a fixed angle: thick in one direction, thin in the other, cut ends |
| Dashes | Short even dashes with round ends, gaps a little longer than the width |
| Flat | Wide, square ends, see-through: a crossing is darker |
| Round | Like Flat, with round ends |
| Dry | Like Flat, with long streaks of paper showing through |
| Solid | Like Flat, but a crossing is not darker |
| Smooth | One even grey, round ends |
| Soft edge | Full in the middle, fading out to nothing |
| Grain | An even, fine, irregular grain, with a clear edge |
| Spray | Dense in the middle, single specks outside the edge |
| Fine dots | Small dots in a tight grid turned by 45 degrees |
| Dots | The same grid, about twice as wide, with bigger dots |
| Lines | Thin parallel lines that rise to the right at 45 degrees |
| Crossed | Thin lines in both directions at 45 degrees |

Light, Medium and Dense: bigger dots in the same grid, lines closer together, more grain. The sizes of dots and gaps belong to the sheet, not to the size of the brush.

## Eraser and Undo
- **Spot** removes what is touched. **Whole line** removes everything that was drawn without lifting.
- So every stroke is kept as data: tool, style, grey, opacity, density, spread, the mirror setting, its points, and its width on the sheet, which follows from the size and the zoom at which it was drawn. A shape is kept as its kind, its two corners, Inside and Sides, with the look of its tool. A fill is kept with its area. The picture alone is not enough.
- Whole line takes the newest line that is touched. Copies made by Mirror count as one line (proposed).
- A Spot is a stroke too: it erases only what was drawn before it. Undo brings back a spot, a whole line and Clear. Redo is empty after a new stroke.
- Undo must not redraw a long drawing stroke by stroke: keep a finished picture of the older strokes. How many steps are kept depends on the memory, at least 20.

## More (proposed)
- **Paper:** plain, dots, lines, grid. Paper is not erased, and Save asks once whether it belongs in the picture.
- **Mirror:** 2, 4, 6 or 12 parts.
- **Trace a photo:** a picture from the Gallery, faint below the sheet, never saved with the drawing.
- **New** starts an empty sheet. The present drawing is kept.
- **Open** is a page of the earlier drawings, newest first, 3 in a row, with New, Copy, Delete and Back. A tap opens a drawing. A long press selects one, as in the Gallery, and it gets a thicker edge. Copy or Delete then acts on it. Delete asks first.
- **Copy** (asked for by the owner) makes a second drawing with all its strokes, its paper and its mirror setting, and opens it. The first stays as it is. The copy starts with an empty Undo, and has a picture of its own in `pictures/Drawings` only after its own Save. When there is no room, or a computer
  has the drive, nothing is copied and the strip for messages says so. A test changes the copy and compares the first: it is still the same.

## Keeping and saving
- The drawing **saves itself** (proposed): the strokes, a moment after lifting, in `/mnt/us/inktop/drawings/`, which an update and uninstalling keep. After a crash, an empty battery or Home, Draw opens where it was. So leaving does not ask, with one exception:
- **Leaving when the strokes cannot be saved,** because a computer has the drive or it is full: the house and Close then ask, in a box of Draw's own, "Not saved" with **Try again**, **Stay** and **Leave anyway**. Try again leaves as soon as it is saved. A touch beside the box is Stay.
- **Every drawing stays in Draw,** with its strokes, and can be opened and changed there again.
- **Save** also writes its picture, a PNG, into `pictures/Drawings`. Saving the same drawing again replaces its own picture and makes no second one. If that picture is no longer there, because it was deleted, renamed or moved in the Gallery, it is made anew.
- The Gallery shows the picture, in its [Folder view](files.md#gallery) under "Drawings", and there it can be set as wallpaper. The lock screen comes later.
- Deleting a picture in the Gallery does not delete the drawing in Draw. Deleting a drawing in Draw asks first, and asks whether its picture goes too.
- All writing goes through `lib/places.lua`. While a computer has the drive, or when it is full, drawing goes on and the strip for messages says that it is not saved.

## Rules
- **Dark mode** changes the status bar, the bars, boxes, buttons, icons, words and edges, and nothing else. The sheet stays white, and strokes, the 16 greys in the picker, the grey in the bar and the samples keep their true colour. Black is always black, on the sheet, in the picker and in the saved picture. The test page got this wrong: the Kindle turns round everything it shows in dark mode, so the sheet went black and the greys turned round. The app has to draw these parts turned round beforehand, as the Gallery does for its pictures. A test compares every pixel of the sheet and of the grey tiles in both modes. See [ui.md](ui.md).
- **Glass:** while drawing, only the new piece of line is refreshed, never the page. One full refresh in 16 greys after Clear, after a zoom and on leaving, none while drawing.
- **Touch:** only the first finger counts. A line goes on when the finger comes back from a bar.
- **Memory:** the Kindle has about 200 MB free. One grey picture of the sheet is about 1.5 MB. Say in the log what a drawing with 500 strokes needs.
- **Icons:** thirteen finished files, `draw-pen`, `draw-marker`, `draw-shade`, `draw-shapes`, `draw-fill`, `draw-eraser`, `draw-recent`, `draw-undo`, `draw-redo`, `draw-move`, `draw-zoom`, `draw-full` and `draw-more`, in [design/icons](design/icons), taken from the agreed design. Copy them, do not redraw them. Grey is a filled circle in the picked grey, drawn by the code. The tile on the home uses `draw-pen` (proposed).
- No code, brushes or patterns from others without a licence that fits; see [credits.md](credits.md).

## Building it: all in one go
1. The page, Pen in all styles, Grey, both erasers, Undo, Redo, Clear, saving itself, Save.
2. Marker, Shade, Shapes, Fill, Recent.
3. Zoom, and More: Paper, Mirror, Trace, Full canvas, New, Open and Copy.
4. The Gallery's switch Date | Folder, from [files.md](files.md#gallery).

In this order, each step working before the next. The small open points in [fixes.md](fixes.md#open-points-for-the-draw-build) belong to the same build.

**Tests on the laptop for Shapes and Recent:** every shape with each of the three tools, Empty and Filled, Free and Even; one Undo takes a whole shape away; a drag below 8 pixels draws nothing. In Recent: a changed option alone adds nothing, a drawn stroke does, the same look moves to the top, the
13th pushes out the oldest, a tap brings back every setting, and the list is there after a restart.

**The HTML counts for the look.** For each screen, the builder makes a picture of the real page and compares it with the same screen of the [HTML design](design/draw/draw-design.html), in light and in dark, and corrects until sizes, gaps, corners and tones match. Without the HTML the build does not start.

**Folders** (owner, 2026-12-28): `kindle/` holds the system parts of Inktop, `apps/` the owner's own apps and games, each in its own folder.
- **In the repository,** all of Draw is in `apps/draw/`: its Lua files, without subfolders, its tile `draw.app`, and `parts.txt`, the list of what goes to the Kindle. The icons stay in `docs/design/icons/`. The tests stay in `tests/`, for the app as `tests/test-draw-app.py`, because `test-draw.py` belongs
  to the test page.
- **On the Kindle** nothing differs from the other parts: the code in `inktop/draw/`, the tile in `inktop/apps/draw.app`, the list in `inktop/parts/draw.txt`. `parts.txt` names the files as they are there.
- **Drawings are outside the app's folder,** in `/mnt/us/inktop/drawings/`, with the settings of Draw and Recent. No list names them, so an update or uninstalling never touches them. The pictures are in `/mnt/us/pictures/Drawings`. Uninstalling says that both are kept.
- **The installer finds apps by itself,** so a later game needs no new installer code. An app is a folder `apps/<name>/` with a `parts.txt`, or `apps/<name>/kindle/` with one, for an app that also has a phone part, such as Daily. A folder without a list is passed over, so Daily is left alone for now.
  - `laptop/parts.sh`: `source_of` takes `inktop/<name>/...` and `inktop/apps/<name>.app` from the app's folder when there is such an app, else from `kindle/` as today. `install_part` takes its list from there in the same way. An app may not have the name of a system part; the installer then stops.
  - One pair of scripts for all apps: `laptop/install-app.sh <name> <drive>` and `laptop/uninstall-app.sh <name> <drive>`. Installing the home also updates the apps that are on the Kindle, as it does for the other parts.
  - `tests/fake_kindle.py` puts the apps on the pretended Kindle too. `tests/test-install.sh` checks their lists, files and icons as for the other parts, and installs, updates and uninstalls Draw with a drawing on the drive that must still be there. `tests/run-all.sh` also checks shell scripts in
    `apps/`, without Daily's.

## Open, for the owner
- Doodles only for now, no pages for handwritten notes (proposed).
