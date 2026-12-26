# Home screen

Layout from the planning chat, 2026-12-26. It replaces the earlier "few icons near the bottom".

```
+------------------------------+
| Amazon status bar            |
| 13:47                        |
| Saturday, 26 Dec             |
|                              |
|  [Read]   [Files]  [Browser] |
|  [Term.] [Connect] [Settings]|
|  [ .. ]   [ .. ]    [ .. ]   |
|                              |
| [All apps]       [Wallpaper] |
+------------------------------+
```

- Amazon's status bar on top. Large clock and date on the left.
- A 3x3 grid of icons on white tiles with black outlines, 280x244 px each, over a full-screen grey wallpaper.
- Bottom buttons: **All apps** and **Wallpaper**. **Amazon home** is always reachable from All apps.
- First icons: Read (KOReader), Files, Browser (Amazon's), Terminal (kTerm), Connect, Settings (Amazon's).
- No dead icons: Tasks, Notes and Games appear only when they work. Unused places stay empty.
- The look is the owner's own, not Inkwell's.

## Behaviour
- A tapped tile inverts straight away. Redraw only what changed. No animations.
- Icons can be rearranged. Wallpaper can also be set from Files.
- Opened by hand from the library at first. Amazon's home stays installed.
- A file named `DESKTOP_OFF` at the top of the Kindle's drive skips our home.
- KOReader opens Amazon's home when it exits, so ours must handle that (see `device.md`).
