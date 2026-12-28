# Daily: the approved look
Approved by the owner on 2026-12-27. [look.html](look.html) is the design itself: 23 screens, each light and dark, 372 x 780 CSS px. Open it in Chrome from inside the repository; it takes its fonts from there.
All content is made up. It is never published.

**The design counts.** Where a text says something else about the look, the design is right. Where the design leaves something open, stop and ask; do not invent.

- Take sizes, greys, corners, borders, fonts and spacing from the CSS in `look.html`. The values there are CSS px at a phone width of 372.
- On other phone widths the side margins, text and buttons keep their size and only the cards get wider. On a wide window the app is one column of at most 430 px in the middle. Nothing
  scales up. Larger text set in the phone still works.
- Buttons look small, but react to a finger in an area of at least 44 px high where there is room, without showing it. Lines in Notes are 32 px.
- The pictured phone keyboard is only a stand-in.
- Titles: DM Serif Display. Everything else: Inter. Both are open fonts; ship them with their licence files.

| Screens | State |
| --- | --- |
| 01 to 11 | With everything connected. The owner saw and approved these |
| 12 to 15 | A new phone, nothing connected. Drawn after the approval, in the same look |
| 16 to 23 | Small screens. Drawn after the approval, in the same look |

Screens that are not drawn (edit event, edit type, look, week start) use the same parts: edit is the add screen with a quiet "Delete" link below; a choice of two or three is the row of
joined boxes under "Repeat".

## How it behaves
- **Home** is preview and menu: a tap on a card opens its page. The bar below opens Sync and settings.
- **Notes:** a tap on a line writes there. Each note has one dot in the margin, left of the double line; its further lines have none. Every dot is the same, filled
  and dark, also for a done note and for "New note". Enter starts a new note. Backspace at the start joins it to the one above; Backspace
  in an empty note removes it. Saved while typing, without a button. A tap on the free page goes to "New note".
- The pencil and the three drag lines show only on the note in use. The pencil takes the place of the dot. An empty "New note" keeps its dot. The pencil opens Done, Archive, Delete below it. Done strikes the text and keeps its place. The box at the top right opens
  Archived notes.
- **Calendar:** a tap on a day marks it and the list shows only that day; a second tap shows the month again. The month never moves or changes height.
- **Back** always leads to the page before, and the page is where it was.

## Changed from the drawings the owner saw
**Notes, 2026-12-28, asked for by the owner** (02, 03, 13, 16): the dots stand in the margin and are all the same, the pencil replaces the dot, and the drag sign has three lines instead of two. The text
starts 16 px further left. The hollow and the grey dot are gone.

Before that only content, not the look: the address is `name@example.com`, and on Exercise the 26th is done instead of the 23rd, because otherwise the streak could not be 4.
