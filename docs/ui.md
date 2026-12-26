# Windows and look

The shared window base for Inktop's own screens. Set by the planning chat on 2026-12-26; the owner can change any of it.
The start of it is in `kindle/inktop/ui/` and passed its first test on the Kindle. Remote's page is built on it.

Why: text painted with `eips` is not a window. Touches go through it to the app underneath, and the library and home draw over it.

## How it is built
- Lua with GTK 2.20, run by KOReader's LuaJIT. No compiler is needed.
- Used for Remote and the approval popup now. Home and Files are decided after measuring. If Lua is too slow, only those screens
  move to C.
- Screens call our own small set of functions, never GTK directly, so that such a move is possible: **page**, **popup**, **text**,
  **button**, **status row**.
- Build only what Remote needs. Lists and the icon grid come with the screens that use them.
- The library launcher stays in front until its script ends, so that script opens the window itself, with the line
  `# DontUseFBInk` to stop the launcher printing over the screen.

## KOReader is required
For now, and also in the first public release. The README lists it, and the installer stops with a clear message without it.
- Do not copy KOReader's Lua code (AGPL).
- Possible later: ship our own LuaJIT and `dropbear`, after checking their licences.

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

## Light and dark
Wanted by the owner: Inktop follows the Kindle's own dark mode setting. It has no switch of its own.
- It covers the full environment: home, icons, Files, Remote, popups, Settings pages, the lock-screen dashboard, the task app and
  every later app.
- Icons are drawn in the text colour, or have a version that works on dark.
- The style file names colours by role: page, text, border, main button, main button text. It holds a light and a dark set. Screens
  use the roles, never "black" or "white".
- Dark mode inverts the whole display, our windows included. So screens always draw with the light set and never invert again. The
  dark set stays unused on this Kindle.
- Pictures and wallpapers would turn into negatives. `ui.lua` inverts them first, so they look normal.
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
