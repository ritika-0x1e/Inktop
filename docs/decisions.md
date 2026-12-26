# Decisions

All by the owner unless marked "proposed".

| Date | Decision |
| --- | --- |
| 2026-12-26 | Keep Amazon's status bar, Wi-Fi and account settings. Amazon's home, library and recommendations are not wanted |
| 2026-12-26 | Light, static, vintage feel, with icons and simple wallpapers |
| 2026-12-26 | Do not copy Inkwell. Learn from it how to get things working; the look is our own |
| 2026-12-26 | Home is a wallpaper home: picture behind, icons on top |
| 2026-12-26 | Any laptop can connect by cable with an easy script and a guide |
| 2026-12-26 | The Kindle asks for approval when a laptop connects |
| 2026-12-26 | Daily use works by touch. SSH is for building and big changes |
| 2026-12-26 | Build on Amazon's interface instead of trying Inkwell first (decision card) |
| 2026-12-26 | The planning chat owns `docs/` except `build-log.md`. Claude Code writes code and `docs/build-log.md` |
| 2026-12-26 | Make it public and usable by other people |
| 2026-12-26 | The name is **Inktop**: "a lightweight desktop environment for jailbroken Kindles, with a vintage, analogue feel" |
| 2026-12-26 | Licence later. Build first, publish after |
| 2026-12-26 | Files is extensible: things done often in the terminal or over SSH can be added as actions |
| 2026-12-26 | Remote (on/off for SSH) and System join the first icons. While Remote is off, no laptop can connect or ask |
| 2026-12-26 | The clock is only the time and date on the home screen. No clock app, timer, stopwatch or Pomodoro |
| 2026-12-26 | The dashboard is part of the Kindle side, not of the task app: a lock-screen wallpaper with widgets from the Kindle, KOReader and the task app. The app syncs with Drive; the dashboard only asks the app |
| 2026-12-26 | SSH over Wi-Fi first, by key only and off by default. The cable is a backup, added later (decision card). This changes the order of "any laptop can connect by cable" above |
| 2026-12-26 | The approval popup has three choices: Allow once, Always allow, Deny |
| 2026-12-26 | The full environment has light and dark mode and follows the Kindle's own setting, with no separate switch |
| 2026-12-26 | Weather is part of the first home, next to the clock |
| 2026-12-26 | Order after Remote, suggested by the owner: replace Amazon's home with ours and the basics first, then add Files, browser, daily app and lock-screen dashboard one by one |
| 2026-12-26 | Home icons are four in a row, and the block is centred on the screen both ways |

## Set by the planning chat, the owner can change them
| Date | Choice |
| --- | --- |
| 2026-12-26 | Lua with GTK for Remote and the approval popup. Home and Files are decided after measuring |
| 2026-12-26 | KOReader is required for now, also in the first public release |
| 2026-12-26 | The window base is part of step 1 and holds only what Remote needs |
| 2026-12-26 | Remote has four screens: off, starting, on, problem. Closing the page leaves Remote on |
| 2026-12-26 | The look in [ui.md](ui.md): white page, black text, rounded outlines, no solid title bar |
| 2026-12-26 | Home: icon order, one small file per app, All apps and Wallpaper buttons only when they work, takeover until the next restart, "Kindle home" pauses it. Details in [home.md](home.md) |

## Proposed, waiting for the owner
- Terminal icon opens kTerm; Read opens KOReader.
- After the home takes over: Send to Kindle, saved commands, our terminal, then trying KOBrowser.
