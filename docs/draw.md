# Draw

Drawing with a finger on the Kindle. The owner's idea; the design was agreed on 2026-12-28. How it looks is described under "The look".
A test page is made first, and what it shows on the Kindle can change this doc. The owner decided on 2026-12-28 to build the whole app in one go, without waiting for that result. So the way of drawing is one setting in `device.conf`, and only one place in the code asks for it.
Marked "proposed": suggested by the planning chat, not objected to, still the owner's to change.

## Step 0: the test page
In `tests/kindle/`, not part of the app. It answers what only the Kindle can:

| Question | If the answer is bad |
| --- | --- |
| Does the line keep up with the finger, and with which of the three ways of drawing? | Pen in pure black and white while drawing, the real look after lifting. If that is too slow as well, no Draw |
| How do the 16 greys look while drawing and after lifting? | Fewer greys, or greys only after lifting |
| Can Grain, Spray and Soft edge get darker while rubbing? | They get darker only after lifting, like the others |
| Do two fingers or a resting hand disturb it? | Only the first finger counts |

**Result:** not tried yet. The planning chat writes it here, and names the way that the app uses.

## The page
- **Top bar,** below the status bar: Pen, Marker, Shade, Eraser, Grey, Undo, Redo, More. No title line. The house of the Home button stands at the far right, in the same place as on every page (proposed).
- **The sheet** fills everything between the bars.
- **Bottom bar:** Close on the left, Clear and Save on the right.
- A tap on a tool selects it. A second tap opens its options in a box below the bar. A tap on the sheet closes the box and draws nothing.
- The tool, its options and the grey are remembered until the next time.

## Tools
| Tool | Styles | Other options |
| --- | --- | --- |
| Pen | Fineliner, Brush, Pencil, Calligraphy, Dashes | Size |
| Marker | Flat, Round, Dry, Solid | Size |
| Shade | Smooth, Soft edge, Grain, Spray, Fine dots, Dots, Lines, Crossed | Size, and density: Light, Medium, Dense |
| Eraser | Spot, Whole line | Few sizes, for Spot |

- **Grey** is one picker for all tools: all 16 greys and the last four used. No tool has a grey of its own.
- **Size:** five steps, as drawn. A slider instead is still open.
- **Getting darker:**
  - Grain, Spray and Soft edge while rubbing, without lifting, up to the picked grey and never beyond it.
  - Smooth, Fine dots, Dots, Lines, Crossed and Marker only after lifting, so that an area can be filled evenly.
- **Opacity** 25, 50, 75 or 100 %. At first 50 % for Shade and 100 % for Pen (proposed).
- Soft edge gets a little grain, so that no steps show between the greys (proposed).
- Dots, Lines and Crossed follow one pattern that is fixed to the sheet, so that two strokes side by side join without a seam (proposed).

## The look
Pixels of the Kindle's own screen, 1072 wide.

- **Top bar** 120 high, a thin black line below it. Each button is an icon of 46 with its name under it. The selected tool is white on black. Grey shows a filled circle in the picked grey, with a white and then a black ring.
- **Box of options:** below the bar, 24 from the sides, white, a thick black frame with round corners. From the top: Style, Size, and for Shade also Density.
- **Style:** tiles with a small sample of the real stroke and the name below. Pen has 5 in a row, Marker 4, Shade 4 in two rows. The selected one has a thick black frame and a bold name.
- **Size:** five square tiles with a black dot of 8, 16, 28, 48 and 76. The selected one has a thick frame. **Density:** one bar with three parts, the selected one white on black.
- **Grey box:** "Grey, for pen, marker and shade", 16 square tiles in two rows of 8, black to white, then "Used last" with four. The selected one has a black ring with a white gap.
- **Bottom bar:** words only, bold.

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

Light, Medium and Dense: bigger dots in the same grid, lines closer together, more grain.

## Eraser and Undo
- **Spot** removes what is touched. **Whole line** removes everything that was drawn without lifting.
- So every stroke is kept as data: tool, style, size, grey, density, opacity and its points. The picture alone is not enough.
- Whole line takes the newest line that is touched. Copies made by Mirror count as one line (proposed).
- A Spot is a stroke too: it erases only what was drawn before it. Undo brings back a spot, a whole line and Clear. Redo is empty after a new stroke.
- Undo must not redraw a long drawing stroke by stroke: keep a finished picture of the older strokes. How many steps are kept depends on the memory, at least 20.

## More (proposed)
- **Paper:** plain, dots, lines, grid. Paper is not erased, and Save asks once whether it belongs in the picture.
- **Mirror:** 2, 4, 6 or 12 parts.
- **Trace a photo:** a picture from the Gallery, faint below the sheet, never saved with the drawing.
- **Zoom.**
- New drawing, and Open: the earlier ones.

## Keeping and saving
- The drawing **saves itself** (proposed): the strokes, a moment after lifting, in Inktop's own folder, which an update keeps. After a crash, an empty battery or Home, Draw opens where it was. So leaving never asks.
- **Save** makes a PNG in `pictures/Drawings`. The Gallery shows it, and there it can be set as wallpaper. The lock screen comes later.
- All writing goes through `lib/places.lua`. While a computer has the drive, or when it is full, drawing goes on and the line for messages says that it is not saved.

## Rules
- **Dark mode:** the drawing is a picture and looks the same in both modes. The bars and boxes go dark. See [ui.md](ui.md).
- **Glass:** while drawing, only the new piece of line is refreshed, never the page. One full refresh after Clear and on leaving, none while drawing.
- **Touch:** if the touch device is read directly, it is let go when the page closes, crashes, is covered, or the Kindle locks. No line may count twice.
- **Memory:** the Kindle has about 200 MB free. One grey picture of the sheet is about 1.5 MB. Say in the log what a drawing with 500 strokes needs.
- **Icons:** seven finished files, `draw-pen`, `draw-marker`, `draw-shade`, `draw-eraser`, `draw-undo`, `draw-redo` and `draw-more`, in [design/icons](design/icons), taken from the agreed design. Copy them, do not redraw them. Grey is a filled circle in the picked grey, drawn by the code. The tile on the home uses `draw-pen` (proposed).
- No code, brushes or patterns from others without a licence that fits; see [credits.md](credits.md).

## Building it: all in one go
1. The page, Pen in all styles, Grey, both erasers, Undo, Redo, Clear, saving itself, Save.
2. Marker and Shade.
3. More: Paper, Mirror, Trace, Zoom, earlier drawings.

In this order, each step working before the next. A part of its own with its install and uninstall list, as for Files.

## Open, for the owner
- Five sizes or a slider.
- Mainly doodles, or also handwritten notes? Notes would need several pages and a finer pen.
