# Windows and look

The shared window base for Inktop's own screens. Set by the planning chat on 2026-12-26; the owner can change any of it.
The start of it is in `kindle/inktop/ui/` and passed its first test on the Kindle. Remote's page is built on it.

Why: text painted with `eips` is not a window. Touches go through it to the app underneath, and the library and home draw over it.

## How it is built
- Lua with GTK 2.20, run by KOReader's LuaJIT. No compiler is needed.
- Used for every screen: Remote, the popup, home, Files, Gallery, Browser, dashboard. If Lua turns out too slow on the Kindle, only the slow screens
  move to C.
- Screens call our own small set of functions, never GTK directly, so that such a move is possible: **page**, **popup**, **text**,
  **button**, **status row**.
- Build only what a screen needs.
- The library launcher stays in front until its script ends, so that script opens the window itself, with the line
  `# DontUseFBInk` to stop the launcher printing over the screen.

## KOReader is required
Until version 4: the first release has its own copies, see [release.md](release.md#what-inktop-borrows-from-koreader-today).
For now. The README lists it, and the installer stops with a clear message without it.
- Do not copy KOReader's Lua code (AGPL).

## Style
All of this is in one style file. Sizes are for a 1072x1448 screen and are scaled from the real screen size.

| Part | Look |
| --- | --- |
| Page | White with black text in light mode, 56 px side margin, Amazon's status bar stays on top. On the Paperwhite 4 the page is 1072x1347, starting 101 px down |
| Letters | A sans-serif already on the Kindle; monospace for commands and codes |
| Text sizes | Title 64 bold, text 36, small 32 |
| Borders | 3 px, corners rounded 18 px |
| Buttons | Remote's sit side by side in the bottom bar, equal halves of the width, 88 px high. The main action is filled (black in light mode), the others are outlined |
| Tap | The button inverts at once |
| Bottom bar | 104 px high, holds the buttons |
| Remote's rows | Status rows 84 px high, 32 px between parts. A row with an arrow can be tapped |
| Popup | Page-coloured box with an 8 px border |
| Movement | No animation. Redraw only what changed |

**Another screen in the same window** (round 3):
- `window:change(build, whole)` draws only what differs. With `whole`, a reason in words, it draws all of the page.
- `lib/glass.lua` is for pages that open a picture over the whole page, the Gallery and Files. They call `glass.change(view)` in place of `window:change()`. Another screen is then drawn whole, and one full refresh
  takes the shadow away, 1 s after the last drawing and never while something loads. When it is asked for: [fixes, round 3](fixes.md#2-opened-pictures-leave-a-white-bar-and-a-shadow).

## Light and dark
Wanted by the owner: Inktop follows the Kindle's own dark mode setting. It has no switch of its own: the one in
  Amazon's quick panel is enough (owner, 2026-12-27).
- It covers the full environment: home, icons, Files, Remote, popups, Settings pages, the lock-screen dashboard, the task app and
  every later app.
- Icons are drawn in the text colour, or have a version that works on dark.
- The style file names colours by role: page, text, border, main button, main button text. It holds a light and a dark set. Screens
  use the roles, never "black" or "white".
- **The theme goes dark, pictures stay as they are** (owner, 2026-12-27): wallpaper, Gallery, pictures on web pages, covers and previews look the same in both modes, without a negative and without
  darkening.
- On this Kindle the display inverts what we draw with colours, our windows included: text, boxes, tiles, icons. So screens always draw with the light set and never invert again. The dark set stays
  unused here.
- It inverts pictures too, measured on 2026-12-28. So in dark mode a picture is handed over the other way round, which is one setting for each model. A pixmap is only copied with `gdk_draw_drawable`, never with cairo. See
  [fixes, round 3](fixes.md#1-dark-mode-pictures-as-they-are-everything-else-dark).
- What the eye sees in dark mode: white text on black on every Inktop page, and black tiles with a white border. See [home](home.md#version-2-from-the-owners-test-on-2026-12-27).
- The setting is `epdcMode` of `com.lab126.winmgr`: `Y8` is off, `Y8INV` is on. The event `nightModeStateChanged` tells when it changes.
- Open: apps we did not make, such as KOReader and kTerm, have their own colours. Whether Inktop can switch them along is not known.

## Remote's screens

| State | Shows | Buttons |
| --- | --- | --- |
| Off | What Remote does, the current Wi-Fi, and the rows "Connect over" (Wi-Fi or USB cable) and "Allowed laptops" | Turn on, Close |
| Starting, turning off | "Starting..." or "Turning off..." | None. A second tap is ignored |
| On | The laptop command with the address, Wi-Fi name, number of connected laptops, when it turns off by itself, and the row "Allowed laptops" | Turn off, "Close, keep it on" |
| Problem | What went wrong and what to do | Try again, Close |

- Closing the page leaves Remote on. Tapping Remote in the library or on the home reopens the page.
- The page keeps up while it is open: laptops connecting and leaving, and Remote turning off by itself. It then shows Off, with the
  reason.
- Turning off ends open sessions. The number of laptops is in the Connected row, not on the button.
- For 0.5 s after buttons were replaced, taps are ignored.
- If the page crashes, Remote stays on and the page can be opened again.

## Approval popup
"Allow this laptop?" with the laptop's name, and **Allow once**, **Always allow**, **Deny**. No answer in 30 seconds means Deny.
It also shows the 6-digit code, the same as on the laptop. It takes no taps in its first second, so a finger on its way cannot answer it.
See [connect](connect.md#the-approval-popup).

## Keyboard
For names in Files, questions of actions, and the browser. Built and tested on a laptop on 2026-12-27, **not yet tried on the Kindle**.
The layout is a first proposal.
- Our own, at the bottom of the page: four rows of keys at least 90 px wide and high. Letters, a `?123` side with numbers and signs, shift,
  space, delete, Done and Cancel. One line of text above it. A key inverts while touched, and only that key and the text are redrawn.
- A clear button, and a Paste button when something was copied in Inktop.

- The owner likes this keyboard best (2026-12-27). It is used wherever Inktop asks for text. Amazon's own keyboard in its apps, and
  kTerm's, cannot be replaced.

## First-window test: done on the Kindle, 2026-12-26

| Check | Target | Result |
| --- | --- | --- |
| Opens after a tap | under 2 s | 2.1 to 2.3 s. Missed; the owner accepts it for now |
| Memory | under 30 MB | 7.3 MB, about 1.5 MB of it not shared |
| Tap shows | under 0.3 s | In screen memory after 40 to 89 ms; the e-ink's own delay is not measured |
| Home hidden, no touch goes through | yes | Passed |
| Library or app comes back after Close and after a kill | yes | Passed |
| Popup over home and over kTerm | yes | Passed, in 0.5 to 0.6 s |
| Dark mode, also switched while open | recorded | The window stayed open, Close worked, and a corrected picture looked normal. How the text and an uncorrected picture looked was not described |

The launcher uses about 0.6 s of the opening time before our script starts. New screens should open in 2.5 s or less.

## Home icons
Chosen by the owner on 2026-12-28 from drawn sheets, in place of the first line drawings: simple signs, no shading, no small details. They sit on the tiles, above the name. The files are what counts; here is only
where they are used.

| Where | Icons |
| --- | --- |
| Home tiles, and the titles of our pages | `read`, `browser`, `files`, `gallery`, `kindle-home` (Kindle), `terminal`, `remote`, `system`, `settings` |
| Saved commands | `commands` |
| Files | `folder`, `file`, `file-text`, `file-image`, `file-archive`, `file-book`, `lock` for protected folders |
| Weather | `weather-clear`, `weather-partly-cloudy`, `weather-cloudy`, `weather-fog`, `weather-rain`, `weather-snow`, `weather-thunder` |

- The drawings are in [design/icons](design/icons), one SVG each, 64x64. In a tile they are 74 px at 1072x1448. Round ends and joins.
- Drawn for Inktop, in the text colour, so they work in dark mode and when a tapped tile inverts.

## To build: a page ends with its window
**Built and tested on the laptop on 2026-12-27, not yet on the Kindle.** The rule about 10 seconds hidden was left out, because it is not known whether the Kindle hides pages when it
locks. What was built is in `build-log.md`; below is the brief as it was given.

A fault found on 2026-12-27. On the Kindle, two Remote pages from the test of the evening before were still running, 14 hours later, without being seen. Each used about 5% of the processor
all the time. How those two lost their window is not known. In the code of version 2 it can still happen, checked on a laptop with Remote's page:
- **The window is destroyed by something else** (the window manager, Amazon's software): the page goes on. `ui.lua` ends only on `delete-event`, which is a polite request.
- **The window is hidden** and never shown again: the page goes on.
- **Opened twice:** both copies run, and the lower one is not seen.
- **The home ends or is killed:** pages it opened are in groups of their own and stay (read in the code, not tried).

Remote's page looks for news every second, also when nobody can see it, so a page left behind costs battery. All pages use the same `ui.lua`.

What it should do:
- When its window is destroyed, and the page did not do that itself, the program ends at once. Popups that close by themselves do not end their page.
- A page whose window is hidden for 10 seconds ends. This is not for the home, which hides itself on purpose, and not for a page that is only covered by another window.
  - It must never end a page the owner is still using: while the Kindle is locked, with a keyboard, a dialog or one of Amazon's windows in front, or with another page of ours over it.
    After unlocking, the same page is there with what was typed.
  - If a page cannot tell "hidden" from "locked" for sure, leave this rule out. The other rules then have to do.
- A page that is covered or while the Kindle is locked does no repeated work, and catches up when it is seen again.
- Each page runs once. Opening it again ends the old copy first, but only when that is surely the same page of ours.
- A page opened by the home gets the home's process number. When that home is gone and the page is not in front, it ends. A page in front stays, so nothing typed is lost.
- Ending a page never ends Remote's connection: that is a program of its own.
- Tests for each case in `tests/`, with every page of Inktop, and one that counts the processor time of a covered page.

## Page layouts for version 2
From the planning chat, 2026-12-27, built on the laptop the same day. The owner has seen a picture of them and asked for one change, no Dark mode row in System. Where a built page differs in something not listed here, it may stay as it is. Sizes are
for 1072x1448.

**Every page:** the title with its icon, side margins of 56 px and a thin line below. Rows about 106 px high with a grey line between. A footer 102 px high: Close on the
left, or Back on a page inside another, and the page's own buttons on the right. The chosen item has a thick border.

| Page | Layout |
| --- | --- |
| Browser, start | Search box, the list Bookmarks, our keyboard at the bottom |
| Web page | Top: back, forward, address, menu. Footer: page x of y. "Open in Amazon's browser" is always in the menu, and a button on pages that need scripts |
| Files | A line with the path. Folders first, with how many items they hold, then files with their size. Footer: Select, New |
| Gallery | Date headings, three square small pictures in a row. Footer: Select, Find wallpapers. To build: the switch [Date or Folder](files.md#gallery) in the title line |
| Draw | A bar of its own, with the house of the Home button at its right end, and no title line and no footer. See [draw.md](draw.md) |
| Photo | Full screen. Footer: Back, Menu. The menu in this order: Set as wallpaper, Rotate, Rename, Move or copy, Details, Delete |
| System | Battery, free memory and free space across the top. Rows: Clock, Weather place, Reader, Dashboard, Commands, Screen layout, Reset screen layout, About Inktop |
| About Inktop | Everything else System shows today: Wi-Fi, version, largest programs, the credit for the weather data |
| Clock | Four previews, 256 px high, the name at the top right of each, a tick on the chosen one. Footer: Back |
| Remote | As built, with its row Allowed laptops |
| Dashboard | On top the chosen clock and the weather. Below, a card with the current book and how far, and a card with this month and today marked |

- Bookmarks are the links saved with Save link. They stay where they are, so nothing the owner saved is lost.
- The dashboard only shows weather that the home has already fetched, with its time, and leaves it out when it is too old.
