# Windows and look

The shared window base for Inktop's own screens. Set by the planning chat on 2026-12-26; the owner can change any of it.
**Nothing here is built yet.**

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
| Page | White with black text in light mode, 56 px side margin, Amazon's status bar stays on top |
| Letters | A sans-serif already on the Kindle; monospace for commands and codes |
| Text sizes | Title 64 bold, text 36, small 32 |
| Borders | 3 px, corners rounded 18 px |
| Buttons | Full width, 132 px high. The main action is filled (black in light mode), the others are outlined |
| Tap | The button inverts at once |
| Bottom bar | 104 px high, with Close at the left |
| Popup | Page-coloured box with an 8 px border |
| Movement | No animation. Redraw only what changed |

## Light and dark
Wanted by the owner: Inktop follows the Kindle's own dark mode setting. It has no switch of its own.
- It covers the full environment: home, icons, Files, Remote, popups, Settings pages, the lock-screen dashboard, the task app and
  every later app.
- Icons are drawn in the text colour, or have a version that works on dark.
- The style file names colours by role: page, text, border, main button, main button text. It holds a light and a dark set. Screens
  use the roles, never "black" or "white".
- Wallpapers and other pictures must not turn into negatives in dark mode. How to do that is open.

To find out on the Kindle:
- Does dark mode invert the whole screen, our windows included, or only Amazon's own apps? If the whole screen, we must not invert
  again, and only pictures need care. If only its apps, we read the setting and use the dark set.
- How to read the setting, and how to notice that it changed.
- Apps we did not make, such as KOReader and kTerm, have their own colours. Whether Inktop can switch them along is open.

## Remote's screens

| State | Shows | Buttons |
| --- | --- | --- |
| Off | What Remote does, and the current Wi-Fi | Turn on, Close |
| Starting | "Starting..." | None. A second tap is ignored |
| On | The laptop command with the address, Wi-Fi name, number of connected laptops, when it turns off by itself, and the code marked "first time only" | Turn off, "Close, keep it on" |
| Problem | What went wrong and what to do | Try again, Close |

Closing the page leaves Remote on. Tapping Remote in the library or on the home reopens the page.

## Approval popup
"Allow this laptop?" with the laptop's name, and **Allow once**, **Always allow**, **Deny**. No answer in 30 seconds means Deny.
A new laptop also shows the 6-digit code. See [connect](connect.md#next-the-approval-popup).

## First-window test
One page with a title, a line of text and a Close button, before anything else is built. The numbers are starting targets.
- Opens in under 2 seconds, uses under 30 MB, and shows a tap in under 0.3 seconds.
- Amazon's home never shows between the library and the window.
- No touch reaches the app underneath.
- Home comes back after Close, and also after the window is killed.
- A small popup started from the background shows over Amazon's home and over kTerm.
- Dark mode: open the window with it off and on, and switch it while the window is open. Record what happens to our window and to a
  picture in it.

If one of these fails, stop and report before building more.
