# Daily, build 2: the approved look, and everything that works without a connection

For the builder, in a new session that knows nothing of the earlier ones. Asked for by the owner on 2026-12-27; details by the planning chat.

**Why this build:** the owner approved drawings, and build 1 looked nothing like them. The brief had said that the text counts and not the pictures. This time it is the other way round:
**the design in [apps/daily/design](../apps/daily/design/README.md) counts.** A page is done when it matches the design, measured, not when it resembles it.

## What does not work yet after this build
Put this list into the log and the last report, corrected by what was really built.

| Screen in the design | After build 2 |
| --- | --- |
| 01 Home, connected | Not built. Home looks like 12: no weather, no current book, no expense totals, no LeetCode streak |
| 07 LeetCode | Not built. The LeetCode card opens the account page, 15 |
| 08 LeetCode account, connected | Not built. In 15 the user name can be typed and saved, but nothing is asked from LeetCode |
| 09 Expenses, 21 Where totals come from | Not built. The Expenses card opens Sync and settings, where Connect is |
| 10 Sync and settings, connected | Not built. It looks like 14. **Connect** only says that it comes with the next build |
| 23 Pair the Kindle | Not built |
| 11 Kindle dashboard | Works as a draft on the phone. **Send** only says that it comes with a later build |
| 20 Widgets | Both switches are saved. **Lock screen** has no effect before there is a Kindle side |

Everything else in the design works: 02 to 06, 12 to 20 and 22.
Build 3 is the Worker, the Google sign-in, Drive, LeetCode and expenses. Do not start on it, and never show invented data in the real app.

## Read first, in this order
1. `CLAUDE.md`. Its "current step" is this page.
2. This page.
3. [apps/daily/design/README.md](../apps/daily/design/README.md), then `look.html` beside it: open it in Chrome, and read its CSS and its elements. It has no script.
4. [daily.md](daily.md): "Daily", "Widgets", "Data" and "Settings". The parts about the lock screen, the Worker and the sign-in are not for this build.
5. `apps/daily/BUILD-LOG.md`, `apps/daily/README.md` and `apps/daily/shared/README.md`.

[daily-build-1.md](daily-build-1.md) is finished. Its pages, its look and its table of sizes no longer hold.

## The code as it is now
On `main` since commit `ff97813`: `apps/daily/` works offline as an installed web app, with 119 tests that passed. Plain HTML, CSS and JavaScript, no framework, no build step.

| Part | Keep or change |
| --- | --- |
| `shared/data.js`, merging, `phone/js/store.js`, `phone/sw.js` (offline, updates in one go) | Keep. They are tested |
| `shared/rules.js`, `view.js`, `config.example.json`, samples | Small changes, see [below](#changes-in-the-data) |
| `phone/app.css`, `shared/sizes.json` | Replace. Start from the CSS in `look.html`, do not adapt the old one |
| `phone/js/page-*.js`, `draw.js`, `app.js` | The pages are built anew; what saves, asks and moves things can stay |
| `phone/pages.css` with `about.html`, `privacy.html`, `terms.html` | Same text; colours, fonts, top bar and cards of the design |

    python3 apps/daily/tests/site.py serve            then open http://127.0.0.1:8321/Inktop/
    python3 apps/daily/tests/run.py                   all tests
    python3 apps/daily/tests/pictures.py FOLDER       pictures of every page

- Needs Python 3.10 and Chrome, no packages. Python, not Node, for all tools and tests (owner).
- Opening `index.html` from the folder does not work: `site.py` puts the files together and fills in version and checksums. If port 8321 is taken, somebody is looking at the app; use another port.
- `site.py` publishes only the files on its list (`PHONE`, `SHARED`). The new font and its licence have to be added there, `design/` never.
- `apps/daily/.env` is the owner's, ignored by git. Do not change it and do not repeat what is in it.
- An installed version changes only after Daily was fully closed. When something looks old in the browser, that is why.
- The touch helpers in `tests/chrome.py` send real touches. Setting a field's value by script does not prove that typing works.

## Rules for this build
- Work only in `apps/daily/`, and in `.github/workflows/daily-phone.yml` if a file name in it changes. **Another session is working in the same folder** on `kindle/`, `laptop/` and the
  top-level `tests/`: its uncommitted files are not yours, leave them exactly as they are.
- Log in `apps/daily/BUILD-LOG.md`, in a new part "Build 2". What is wrong in a doc goes there under "For the docs". Do not change `docs/` or `apps/daily/design/`.
- Git only for reading. No commit, stage, stash, checkout or branch.
- Do not run `tests/run-all.sh`: it disturbs the other session. Stop only programs you started yourself, by their number, never by name (`pkill chrome` would hit the owner's browser).
- No `sudo`, no downloads, nothing on the Kindle, no publishing.
- Invented, neutral data only. No real names, addresses or event types from this laptop, also not from other folders.
- If the design and a text differ, or the design leaves something open that [What is settled](#what-is-settled-where-the-design-is-silent) does not answer: **stop and ask**. Do not invent, and
  do not decide that something is "too small" or "clearer" another way. That is how build 1 went wrong.

## Way of working
**Step 1: the measuring tool.** `apps/daily/tests/compare.py FOLDER` opens a screen of `look.html` and the same page of the real app, both at 372 x 780 and 2x, light and dark, with
[the design's content](#content-for-comparing) and the clock at 27 December 2026. For each screen it writes:
- one picture with only the design and the app side by side, for the owner. The difference of the two is a separate file, with `difference` in its name: laid over each other, two lines of text look like a fault;
- a list of every text and every box (card, button, line, icon, symbol, switch): position and size in both, font, size, weight, colour, background, border, corners. It marks each one that
  differs: more than **2 px** in position or size, or **any** difference in font, size, weight, colour, border or corners;
- everything that is only in one of the two.

First show that the tool works: comparing the design with itself gives nothing, and moving one card by 3 px in a copy is found.

**Notes changed on 2026-12-28**, after the first try: dots, pencil and drag lines. See "Dots and drag lines" in [Notes](#notes) and the changed 02, 03, 13 and 16.

**Step 2: Notes, then stop.** Build Notes complete: 02, 03, 13, 16 and 17, in the new CSS, with typing. Then stop and give the owner: the pictures from the tool, the list of what differs, and what you
tried by touch. The planning chat compares them with the design. **Go on only when the owner says so.**

**Step 3: the other pages**, in this order: top bar and Home (12), Calendar (04, 18, 19, 05), Exercise (06), Sync and settings with its pages (14, 15, 20, 22), Kindle dashboard (11), public pages. Compare
each page before the next one is begun.

**Step 4:** all pages again, all tests, the other widths, the report.

**What differs is listed, not explained away.** A line in the report for each: screen, what, by how much. "Looks the same" is not a result.

## Look
- **One size for all phones.** Drop the old scaling with the width (`--u`, `--wide`). Every size is the one in `look.html`. Write sizes of text, and of what holds text, in `rem` with 16 px = 1 rem, so
  that they are exact at the normal setting and still grow with larger text set in the phone.
- Check at 360, 412 and 1100 px wide too: at 360 and 412 only cards and fields change their width; at 1100 there is one column of at most 430 px in the middle, bars included, with the stripes over the
  whole window.
- The frames in `look.html` have a fixed height and rounded corners because they are drawings of a phone. The app fills the screen and scrolls when a page is longer. The top bar stays in place while
  scrolling, on Home the bar at the bottom does.
- The parts of a phone with a notch or a bar for gestures are kept free (`env(safe-area-inset-...)`), as now.
- DM Serif Display: take the file from `kindle/inktop/fonts/DMSerifDisplay-Regular.ttf` and its licence from `OFL.txt` beside it, as copies in `phone/fonts/`. Inter is there already.
- **Tests of build 1 that contradict the design give way to it.** That is known for "tap targets at least 44 px" and "contrast at least 4.5". Test instead that the touched area is 44 px high where nothing
  else is in the way, without changing the look. Write the contrasts below 4.5 into the log for the owner; do not change the greys.
- Visible focus for a keyboard, names for screen readers, and text that looks like HTML shown as text: keep what build 1 had.

## Notes
- The page itself is written on: a tap on a line puts the cursor there. **No form, no Add, no Save.**
- One field per note, growing with its text, always the same element for showing and writing, so that nothing jumps when it is tapped. Its text stands on the 32 px lines.
- Enter starts a new note below; in the middle of a note it splits it. Backspace at the start joins it to the one above, with the cursor at the seam. Backspace in an empty note removes it, without a
  question. Joining and removing never lose text.
- **On Android the keys often do not arrive as `keydown`.** Use `beforeinput` (`insertLineBreak`, `insertParagraph`, `deleteContentBackward`) and leave a word that is still being composed alone.
- Pasted text with line breaks stays one note with several lines. Notes of build 1 can hold line breaks too; they show the same way, without a dot on the further lines.
- "New note" is always the line after the last one. It becomes a real note with the first character. An empty one is not saved.
- Saved about half a second after the last key, and at once when the note, the page or the app is left. If saving fails, the text stays on the screen and a message says so.
- Something arriving from another open page must not replace the text or the cursor of the note being written.
- Pencil and drag lines only on the note in use. Pencil: **Done** (or **Not done**), **Archive**, **Delete**, which asks (16). For the last visible line the bar opens above.
- Drag by the three lines at the right of the note's first line; up and down arrow keys on them for a keyboard, as in build 1.
- **Dots and drag lines** (owner, 2026-12-28):
  - Every dot is the same: 6 px, filled, `--ink`, also for a done note, an empty line and "New note". No hollow and no grey one.
  - It stands in the margin, in the 44 px left of the double line. On the note in use the pencil stands there instead. An empty line and an empty "New note" keep their dot when tapped: there is
    nothing to change yet.
  - The text starts 9 px after the margin.
  - Room for the drag lines is kept on every line, also when they are not shown, so that nothing moves on a tap: 28 px at most, the 8 px at the edge included. The first note of 02 then takes two lines at 372 px.
  - The bar under the pencil starts 47 px from the left, so that it covers no dot.
- The paper fills the screen and grows with the notes. The keyboard must not cover the line being written.
- The date on the page is today's.
- Archived notes: **Put back**, and the three dots open **Delete**, which asks.

## Calendar and events
- A tap on a day marks it, and the list below shows only that day, under its date; a second tap on it shows the month again. **The month does not move, the page does not get longer above the list, and Back
  leaves the calendar** as always. The button "Show the whole month" goes.
- **The month has five rows, always**, so that it never changes its height. A month that needs six gets lower rows in the same height; February with four gets the next month's first week.
- Days of the months before and after are pale and cannot be tapped.
- One row in the list per event, by date. First line: its name, or its type's name when it has none. Second line: with a name, the type; without one, how it repeats, or how many days it has. More than one of
  these with a comma: "Bill due, every month".
- The plus at the top opens Add event on the marked day, otherwise on today, or on the first of another month shown.
- **From and To:** see [below](#changes-in-the-data). "Same day" stands in To until an end is chosen. An end before the start is not possible.
- `+ New type` opens New type, and comes back with the new type chosen and everything typed still there.
- Edit event and Edit type are the add screens with a quiet **Delete** below, which asks. Deleting a type that is in use asks what happens to its events, as in build 1.

## The other pages
- **Home:** the weather and Currently reading come from a Kindle, so they are not shown yet. Cards of widgets that are switched off are left out, and LeetCode or Exercise alone takes the full width. LeetCode without a user name: "Add your user name"; with one: "Not checked yet". Notes
  shows the first three that are not done. "On this phone only" stands in the bar.
- **Exercise:** ten in a row, as drawn. The arrow at the top is Reset streak, which asks. The rules of build 1 stay.
- **Sync and settings:** the arrow at the top is pale and does nothing. Under Widgets, "6 of 6 on" counts without the weather, which only the Kindle has. **Look** (As the phone, Light, Dark) and **Week starts on** (Monday,
  Sunday) each open a small page with one row of joined boxes; they apply at once.
- **LeetCode account:** Save stores the user name: letters, digits, `_` and `-`. Leaving the field empty removes it. Nothing is asked from LeetCode, and it is not called "Working".
- **Widgets:** both switches apply at once.
- **Kindle dashboard:** moving, resizing and the rules of build 1 stay; the look is new. The boxes hold the real data, small, because the owner asked for a live preview; the drawing shows most of them empty. When
  comparing, leave out what is inside the boxes. Start layout asks first.
- **Backup:** the four rows do what the old Settings did. Old backups must open.
  - One line that is not in the drawing, below the last card, in the grey style of the hint on 23 (`.hp`): "Clearing this browser's data deletes everything in Daily that is not in a backup." When
    comparing 22, this line is an allowed extra.
- **About, privacy, terms:** the row opens About, which links to the other two and to the fonts' licences.
- **Messages** ("Moved to the archive") are drawn like the pencil's bar: `--deep` with `--on`, corners 5 px, 12.5 px text, above the bottom edge. Questions are drawn like 16.
- **Connect** says "Google Drive comes with the next build." **Send** says "Sending comes when a Kindle can be paired."

## Changes in the data
The format's version stays 1. **Everything saved by build 1, and its backups, must open unchanged.** Test that with files made by build 1, kept as samples.
- **Event:** a new field `end`, a date, only when it is later than `date`. Without it the event has one day. Damaged or earlier than `date`: treated as missing, never thrown away.
  - Every day from start to end has the mark. The list has the event once in each month it touches: "19–20 Dec", "30 Dec – 2 Jan".
  - Repeating moves the start by the rule of build 1 and keeps the number of days. An event that repeats every month can have 28 days at most, one that repeats every year 365.
  - Changing From keeps the number of days.
- **Event type: `hideOnLock` goes away** (owner). Remove the switch, the field and its rule from the phone, the shared rules, the example, the samples and the tests. Old data and settings files that have it still
  open, and it is ignored. An event without a type still gets an empty dot, now also on the lock screen. Correct the sentence in `privacy.html` and its date, and `shared/README.md`.
- **Widget:** beside `use` a new field `lock`, for the lock screen. Missing means on, except for Expenses and Weather. New kind of widget: `weather` and `reading`.
- **Setting:** `leetcode-user`. It is part of the exported settings file, and the export says so.
- **Example settings:** all six widgets on, the weather off, and a fifth type, Trip, with the empty square, as in the design. Somebody who switched a widget off keeps it off.
- Export and import know the new fields; an old settings file still imports.
- `shared/README.md` describes all of it, and the samples have expected output for it, because the Kindle's side must pass the same.

## What is settled where the design is silent
Anything not here and not in the design: ask.
- Exercise: "Done today" is dark, as drawn, when today is done, and light like "Check now" on 08 when it is not. A tap changes it.
- Pages without data: the calendar's list says "Nothing this month" or "Nothing on this day" in the style of a hint; Archived notes says "Nothing archived".
- Home without open notes: "No open notes" in the style of "Not connected".
- A tap on a card of Home opens the page; days and notes inside the card are not separate buttons.
- The app's icon stays.
- Kindle dashboard: a true preview. Frame, colours, fonts and corners as drawn, but the boxes stand where the Kindle's grid puts them, up to 10 px from the drawing. Grid and saved layouts do not change. When
  comparing 11, only this difference in place and size is allowed, and it is listed.
- Kindle dashboard: one box is always chosen; the page opens with the first that is switched on. A box that was just turned off stays chosen, so that it can be turned on again.
- "A new version is loaded" is a message at the bottom edge, once for each version.
- "2 lines could not be read" is a small grey line on Backup, there as long as there are such lines. Those lines are never dropped or overwritten.
- The version number is a small grey line below the last card of Sync and settings.
- Both grey lines are in the style of the hint on 23 (`.hp`). They are allowed extras when comparing 14 and 22.
- Calendar: today stays dark when it is the marked day, with the ring that today has on Exercise (06).
- Notes: Enter at the start of a note opens an empty line above it. A note whose text was deleted completely is removed when it is left. When two notes are joined, the upper one decides whether the
  result is done.
- Archived notes: the three dots open the dark bar with only **Delete**.
- Messages stand in the middle, 14 px above the bottom edge.

## Content for comparing
Taken from `look.html`, as sample data in `tests/`, dated 27 December 2026, a Sunday:
- Compare 12, 13, 14 and 15 with an app that has the sample's events, notes and exercise but no connection; 13 without notes.
- 04: the drawing marks the 16th and still lists the whole month, which the rules do not allow. Compare it with no day marked and leave the 16th's box out; make a second picture with the 16th marked.
- 05: without the keyboard. The rest of the screen counts.
- Best 9 days on 06 needs exercise days before the 30 shown.

## Tests
Beside the tests of build 1, changed only where this page changes something, each reason in the log:
- **By use, with real touches and keys:** tap an empty page and type; tap a line in the middle and type; Enter at the end, in the middle and at the start; Backspace at the start and in an empty note; a text
  that wraps to three lines; type, leave at once, come back: it is there; reload while writing; drag; pencil on the first and the last line; archive, put back, delete.
- Tap a day and tap it again; the month has the same position and height before, during and after, in a month with four, five and six weeks.
- Back from every page, by the arrow and by the browser, to the page before and to the same place on it.
- Events over several days, over the end of a month and a year, repeating, and old events without an end.
- Data, backups and settings files of build 1.
- `compare.py` for each screen in the table above that is built, light and dark; pages at 360, 412 and 1100; text at 150%.
- Nothing of `design/` is published, and nothing from another site is loaded.

**Pictures** go to `~/Desktop/P/inktop-night/screens/daily-build-2/`, never into the repository.

## Done when
Every built screen has been compared, the differences are listed, all tests pass, and the log says what was not tried: a real phone, Android's and the iPhone's keyboards, Safari, Firefox. End with:
the list of what does not work yet, the differences, the changed files, and a suggested commit message. Do not commit.
