# Daily: build log

## Build 1, 2026-12-27: shared parts and the phone app alone
Brief: `docs/daily-build-1.md`. Built and tested on a laptop only. **Not tried on a real phone. Nothing here runs on the Kindle yet.**

### Built
- **`shared/`**: data format with merging, date and streak rules, event repeats, order of notes, the 12-column layout with its check, example settings, sizes, symbols, and samples with their expected output. The format is described in `shared/README.md`.
- **`phone/`**: Home, Notes with Archive, Exercise, Calendar with events and event types, Settings, dashboard editor, and the pages of LeetCode and Expenses that say what is missing. Plain HTML, CSS and JavaScript, works offline.
- **`.github/workflows/daily-phone.yml`**: starts by hand only. It has never been run.
- **Font**: Inter 4.1, Regular and Bold, from its official GitHub release (`Inter-4.1.zip`, sha256 `9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e`), with its licence. Nothing else was downloaded.

### To look at it and to test it
Needs Python 3.10 or newer and an installed Chrome, no packages. (Rewritten from Node on 2026-12-27, see the end.)

    python3 apps/daily/tests/site.py serve               then open http://127.0.0.1:8321/Inktop/
    python3 apps/daily/tests/run.py
    python3 apps/daily/tests/pictures.py FOLDER

The app has to be opened this way, not from the folder: `site.py` puts `phone/` and the needed files of `shared/` together, and fills in the version and the checksums that keep old and new files apart. Nothing else is changed in the files.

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

## Public pages, 2026-12-27: about, privacy and terms
Brief: the owner's message, and "Privacy and terms" in `docs/daily.md`. No sign-in, Worker or anything else was built.

### Built
- `phone/about.html` (the home page for Google's settings), `phone/privacy.html`, `phone/terms.html`, with `phone/pages.css`. Published with the app. Linked from Settings, from `README.md` and from each other.
- They are complete without JavaScript and then follow the phone's light or dark. With JavaScript they take the look chosen in Daily.
- Build settings `DAILY_ADDRESS` and `DAILY_CONTACT`, from the environment or `apps/daily/.env`; the example is `.env.example`. `site.py build` stops when one is missing, wrong or still the example's. `serve` shows invented addresses then.
- `README.md` for this folder.

### Tested, in headless Chrome on a laptop
- All 119 tests pass. New ones: the pages exist, every link inside leads to a published file, links outside are only the known ones, no event type is named, nothing is loaded from another site, 360 and 412 px, light and dark, with and without JavaScript, larger text, offline, from Settings and back.
- Pictures of the three pages were made in both sizes and looks, and one of each page was looked at. They show the tests' invented addresses.
- The outside links were not tested by the tests. They answered once on 2026-12-27; Google's connections page leads to its sign-in.

### Not tried
- A real phone, Safari, Firefox, GitHub Pages. Offline needs the app to have been opened once before.

### To do before publishing
- Set the variables `DAILY_ADDRESS` and `DAILY_CONTACT` in the GitHub repository. The workflow passes them to the build, which stops with a message when one is missing. The workflow still starts by hand only and has never been run.

### To change with the sign-in build
- "This version cannot connect to them yet" (privacy, terms), "Today" (privacy), "This version sends it nowhere" and "What comes later" (about). Check every sentence about Drive, the Worker and the Kindle against what was really built, and set the new date.

### Settled by the owner on 2026-12-27, now promised on the pages
The nine open points were answered and the pages changed. None of this is built yet. The sign-in and Kindle builds must do it, or the pages must change:
1. Worker: Google's token stored encrypted, the Kindle's key only as a hash, no personal data in our logs, Cloudflare's stored logs off, a connection unused for 6 months deleted.
2. The Google account is read with Drive's "about" request under `drive.file`, without another permission. **Check that this works.** The address is kept on the phone and the Kindle, not in the Worker.
3. The last 3 monthly copies are kept.
4. Disconnect gives a lost Kindle no new access, and access it already has ends within about an hour (corrected by the owner). Its data stays on it.
5. Phone: **Delete everything**, which asks first, removes the Drive folder, the phone's data and the connection in the Worker. **Only this phone** is separate. The page calls these buttons planned; what works today is clearing the browser's data for the site. Kindle: **Delete Daily's data** removes its copy and its key.
6. LeetCode: the phone asks through the Worker, which does not store the user name; the Kindle asks directly.
7. The Worker's key is used only for syncing, and nobody looks at the files.
8. Totals from an expense app are called planned. **To test:** whether `drive.file` lets Daily read the expense app's file. The page says it still has to be tested.
9. A note in the app when privacy or terms change. Today only the date shows it.

### For the docs
- `daily.md`, Settings: the build settings table lacks the app's address and the contact link.
- `daily.md`, Privacy and terms: Open-Meteo, the weather service of the Kindle's home, also gets data: the name typed in the search for a place, the rounded position and the internet address. It is on the page.

## Tools and tests in Python instead of Node, 2026-12-27
Asked for by the owner. The app stays plain JavaScript and behaves as before; the only change in it is a comment in `phone/sw.js` that names `site.py`.
Python's standard library only. Nothing was installed.

- `tests/site.py` replaces `site.mjs`, with the same commands. `tests/run.py` runs all tests, `tests/pictures.py` makes the pictures and icons.
- `tests/chrome.py` drives the Chrome on the computer. The tests of `shared/` load the real modules into a page and call them there. No logic of the app is copied into Python.
- The workflow uses the Python and Chrome of GitHub's machine. It still starts by hand only and has never been run.

| Tests | Node | Python | Assertions in Node | in Python |
| --- | --- | --- | --- | --- |
| data | 8 | 8 | 22 | 23 |
| rules | 41 | 41 | 17 | 18 |
| layout | 12 | 12 | 23 | 24 |
| view | 4 | 4 | 14 | 14 |
| publish | 9 | 9 | 36 | 37 |
| browser: pages | 5 | 5 | 8 | 8 |
| browser: public | 10 | 10 | 11 | 11 |
| browser: use | 16 | 16 | 47 | 47 |
| browser: dashboard | 7 | 7 | 17 | 18 |
| browser: offline | 7 | 7 | 17 | 17 |
| **All** | **119** | **119** | **212** | **217** |

Assertions are counted as written in the files, not as often as they run.

Compared before the Node files were deleted:
- The built site is the same, file by file: 32 files, with the owner's settings and with the tests' settings.
- All 104 pictures are the same, byte by byte.
- Seven faults were put into a copy of the app, one at a time. In all 13 comparisons the same tests failed in both. One suite, the browser tests of use, did not notice a broken time stamp, in either version; the data tests did.

Different on purpose:
- A slightly wrong address in a build setting, such as `https:///x/`, one with `\` or one with `/../`, is now refused. Node repaired it in silence.
- An error is one line, without Node's list of program lines.
- When a test failed, two of the Node suites hung. The Python ones end.

Still to do: run the workflow once by hand; Python and Chrome on GitHub's machine were not tried.

## Build 2, 2026-12-27: steps 1 and 2, the measuring tool and Notes
Brief: `docs/daily-build-2.md`. Stopped after Notes, as the brief says. Laptop only: **not tried on a real phone.**

### What does not work yet
- **Every page except Notes and Archived notes still has the look of build 1**: Home, Calendar, events, types, Exercise, Settings, Kindle dashboard, LeetCode, Expenses, About, Privacy, Terms. Until they are built,
  `phone/old.css` (the old `app.css`) and the new `app.css` are both published, and `app.js` switches between them. `old.css` and `shared/sizes.json` go when the last page is done.
- None of the data changes are in: several days, `hideOnLock`, `lock`, weather and reading, `leetcode-user`, Trip.
- The line on the Backup page ("Clearing this browser's data ...") comes with that page.
- Not in build 2 at all: Google sign-in, Drive, sync, LeetCode, expenses, pairing, Send, anything on the Kindle.

### Built
- `tests/compare.py FOLDER [SCREEN]`: draws a screen of the design and the same page of the app in the same Chrome and compares every text line, box and icon, with the font Chrome really used. Writes a picture (design and app
  side by side), the difference as a separate file, a full list and `summary.txt`. `tests/test_compare.py` tests the tool: all 23 screens against themselves give nothing; a card moved by 3 px, and ten other small changes, are found.
- Notes after 02, 03, 13, 16 and 17: written directly on the page, one field for each note, saved half a second after the last key and at once on leaving. The form to add and edit a note is gone.
- What is still unsaved when the app is closed or reloaded is put aside in the browser's storage at once (`inktop-daily-left`) and taken in at the next opening.
- DM Serif Display with its licence, as copies in `phone/fonts/`. The page's security rule now allows pictures written inside the CSS (`img-src data:`), for the paper's grain.

### Notes changed on 2026-12-28, asked for by the owner
All dots are the same, filled and dark, in the middle of the margin. The pencil replaces the dot on the note in use, the drag sign has three lines, the text starts 16 px further left, and the bar under the pencil
starts 47 px from the left. 25 px are kept free at the right of every line for the drag sign, so the first note takes two lines at 372 px.

### Differences from the design, light and dark the same
| Screen | What | By how much |
| --- | --- | --- |
| 02 | The drawn cursor (1.5 x 16 px) is the browser's own cursor in the app | Chrome draws its own size, and it blinks. 0.01 % of the picture |
| 03, 13, 16, 17 | Nothing | 0.00 % of the picture |

### Not drawn, and how it is now
Settled in the brief: Enter at the start, emptied notes, joining, the three dots, messages, empty lines. Besides:
- A long note in use is grey over all its lines. An empty line in use is not grey.
- Enter after the last note goes to "New note".

### Tested, in headless Chrome on a laptop
All tests of `run.py`. Notes with real touches and keys: `test_browser_writing.py` and `test_browser_pencil.py` hold everything the brief lists, and also: a word being composed, Enter and Backspace without key events,
storage full, a second open page, 360, 412 and 1100 px, text at 150 %, 44 px for the finger, the dots and the pencil in every state. The keyboard itself was only imitated, by a window 320 px high.

A fault found by these tests: a note joined back before its first saving was finished came back. Fixed.

### Not tried
Real phones, Android's and the iPhone's keyboards, Safari, Firefox, screen readers. Two things to look at on a real phone:
- iPhones usually zoom in when a field with text below 16 px is tapped. The design's text is 14.5 px.
- Whether Backspace at the start of a note arrives from every Android keyboard.

### Contrasts below 4.5, not changed
| Where | Light | Dark |
| --- | --- | --- |
| "New note", drag lines, three dots, on paper or card | 2.5 | 3.2 |
| "Nothing archived", on the background and on its stripes | 3.7 and 3.2 | fine |

### Tests changed, and why
- `look.py`: on pages after the design it no longer asks for 44 px and a contrast of 4.5 (the brief). What a finger reaches is tested in `test_browser_pencil.py`.
- The tests of adding, editing, ordering and archiving notes in `test_browser_use.py` are replaced by the two new files; others that used the note form write on the page, or use the event form.
- `test_publish.py`: the greys of the old look are in `old.css`; new: nothing of `design/` is published.
- `chrome.py`: letters are smoothed in greys as on phones, because the laptop's coloured edges made equal pages look different.

### For the docs
- Nothing new. `credits.md` already names both fonts.
