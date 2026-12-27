# Daily: build log

## Build 1, 2026-12-27: shared parts and the phone app alone
Brief: `docs/daily-build-1.md`. Built and tested on a laptop only. **Not tried on a real phone. Nothing here runs on the Kindle yet.**

### Built
- **`shared/`**: data format with merging, date and streak rules, event repeats, order of notes, the 12-column layout with its check, example settings, sizes, symbols, and samples with their expected output. The format is described in `shared/README.md`.
- **`phone/`**: Home, Notes with Archive, Exercise, Calendar with events and event types, Settings, dashboard editor, and the pages of LeetCode and Expenses that say what is missing. Plain HTML, CSS and JavaScript, works offline.
- **`.github/workflows/daily-phone.yml`**: starts by hand only. It has never been run.
- **Font**: Inter 4.1, Regular and Bold, from its official GitHub release (`Inter-4.1.zip`, sha256 `9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e`), with its licence. Nothing else was downloaded.

### To look at it and to test it
Needs Node 24 and an installed Chrome, no packages.

    node apps/daily/tests/site.mjs serve                 then open http://127.0.0.1:8321/Inktop/
    node --test "apps/daily/tests/*.test.mjs"
    node apps/daily/tests/pictures.mjs FOLDER

The app has to be opened this way, not from the folder: `site.mjs` puts `phone/` and the needed files of `shared/` together, and fills in the version and the checksums that keep old and new files apart. Nothing else is changed in the files.

### Tested, in headless Chrome 158 at 360 and 412 px, light and dark
- Without a browser: merging, wrong clocks, damaged lines, streaks, repeats, midnight, time zones, summer time, damaged layouts, settings files.
- In the browser: every page by touch, text that looks like HTML, the browser's back button, midnight with the app open, two open pages, back up and restore into an empty app, storage full or blocked, offline, an update, an update that arrives only in part.
- Every page: nothing wider than the screen, tap targets at least 44 CSS px, contrast at least 4.5, only greys, no request to another site. Also with the phone's text at 150%.
- Pictures of every page are in `~/Desktop/P/inktop-night/screens/daily/`. A selection was looked at, covering every page in at least one size and look; not all 92 files.

### Not tried
- A real phone, Android or iPhone: installing, the downloads of Back up and Export, the date picker, the feel of dragging, screen readers.
- Safari and Firefox.
- The workflow, and the app on GitHub Pages.

### Not built yet
- Google sign-in, sync, the Worker, pairing, Sync page, Send to Kindle (shown, not active).
- LeetCode and expense data and their settings.
- Everything on the Kindle, the lock screen, clock, weather and current book.
- The switch "On the lock screen" for each widget. Until then the editor's Turned off does it, in the draft.
- "Use the Kindle's widgets and order" on the phone's home; the phone's order is fixed.
- The monthly copy of the data, which belongs to Drive.

### Choices made here, easy to change
- Exercise shows 30 days in 6 columns, not 10 as drawn: 10 would be too small to tap.
- If today is already done, Reset streak leaves the count at 1, because it counts from today. The question says so.
- A reset also ends the run for the best streak, so days before and after it are not added up.
- Tapping a day in the calendar shows only that day's events, and Add event then takes that day.
- The phone's home shows the first 8 open notes, four lines of each, and how many more there are.
- An event whose type is gone gets an empty dot, and is left out on the lock screen.
- An update waits until Daily is fully closed. Settings says when one is ready.

### For the docs
- `daily.md`, Widgets: "only weather, calendar and notes are on" for someone new, but the brief's Home has Exercise too. Built with Exercise on.
- `daily.md`, Settings: the table puts events and the layout in `config.json`, while Data makes them entries. Built as entries; the settings file holds look, week start, widgets and event types.
- `daily.md`, In the repository: "deploys only `phone/`" also needs some files of `shared/`, as the brief says.
- `daily.md`, Widgets: the heights of each widget were not given. They are now in `shared/layout.json`, for the owner to look at.
- `credits.md`: add Inter 4.1, SIL Open Font License 1.1, <https://github.com/rsms/inter>.
