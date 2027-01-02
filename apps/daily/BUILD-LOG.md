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

What does not work yet, for the whole of build 2, is in the next part.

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
- `credits.md` already names both fonts.
- Settled by the owner on 2026-12-28 (already in `docs/daily-build-2.md`):
  1. Kindle dashboard (11): a true preview. The boxes stand where they will be on the Kindle; frame, colours, fonts and corners as drawn. The grid and the saved layouts do not change. The difference in place is accepted.
  2. Kindle dashboard (11): one box is always chosen. The page opens with the first box chosen, so the card is always there.
  3. Notices: a new version is a message at the bottom edge, shown once. Lines that could not be read are a small grey line on Backup, there as long as there are such lines, which are never dropped or overwritten.
     The version number is a small grey line below the last card of Sync and settings. Grey lines in the style of the hint on 23.
  4. Calendar (04): today stays dark when it is the marked day, with the same ring as on Exercise (06).

## Build 2, 2026-12-29: steps 3 and 4, all other pages
Laptop only, in headless Chrome: **not tried on a real phone.** Nothing here runs on the Kindle.

### What does not work yet
| Screen in the design | After build 2 |
| --- | --- |
| 01 Home, connected | Not built. Home looks like 12: no weather, no current book, no expense totals, no LeetCode streak |
| 07 LeetCode | Not built. The LeetCode card opens the account page, 15 |
| 08 LeetCode account, connected | Not built. In 15 the user name can be typed and saved, nothing is asked from LeetCode |
| 09 Expenses, 21 Where totals come from | Not built. The Expenses card opens Sync and settings |
| 10 Sync and settings, connected | Not built. It looks like 14. **Connect** only says that it comes with the next build |
| 11 Kindle dashboard | A draft on the phone. **Send** only says that it comes when a Kindle can be paired |
| 20 Widgets | Both switches are saved. **Lock screen** has no effect before there is a Kindle side |
| 23 Pair the Kindle | Not built |

### Built
- Home (12), Calendar (04), Event types and New type (18, 19), Add event (05), Exercise (06), Sync and settings (14), LeetCode account (15), Widgets (20), Backup (22), Kindle dashboard (11), and Edit event, Edit type, Look and Week starts on from the same parts.
- About, privacy and terms with the design's top bar and cards. They are complete without JavaScript. The arrow goes to the page before when that was one of Daily's (`js/public.js`), otherwise up.
- The data changes of the brief: `end`, no `hideOnLock`, `lock`, `weather` and `reading`, `leetcode-user`, Trip. Described in `shared/README.md`. `samples/build-1/` was written by build 1's code and opens unchanged.
- `privacy.html`: the sentence on Hide on lock screen is now about the switch for each widget, the button is called Save a backup, new date.
- Gone: `phone/old.css`, `shared/sizes.json`.

### Differences from the design, light and dark the same unless named
All 16 built screens were measured with `compare.py`. 03, 06, 13, 15, 16, 17, 18 and 20 have none.

| Screen | What | By how much |
| --- | --- | --- |
| 02, 05, 19 | The drawn cursor is the browser's own cursor in the app | 1.5 x 16 px |
| 04, 12 | The drawing has a square on the 31st, but no event for it in 04's list or 18's counts. The app has none | One symbol of 8 px |
| 04 | The drawing marks the 16th and still lists the whole month. Compared with no day marked; a picture with the 16th marked is beside it | |
| 05 | Compared without the drawn keyboard | |
| 11 | The boxes stand where the Kindle's grid puts them (accepted) | Place up to 10.03 px, width up to 12.94 px, height up to 10.12 px |
| 11 | "Not synced yet" instead of "Last synced 21:02" | One text |
| 11, dark | The button says "Light preview", because the preview is already dark | One text |
| 14 | The grey line with the version (allowed) | One line |
| 22 | The grey line on clearing the browser's data (allowed) | Two lines |

The measuring found four faults, all corrected: Save stood 7 px too high, the labels Type, Symbol and Repeat had the wrong size, two rows of Backup were too bold, and the corner of the chosen box was too small.

### Small choices, easy to change
- "Back to this month" and "Off in Settings" are gone, because they are not drawn.
- The hints "In shorter months it begins on the last day." and "In other years it begins on 28 February." stay, only when they apply.
- An event that repeats and reaches over a month's end can stand twice in a month's list, once for each time.
- 11: "+ Weather" also turns on "Use it" for Weather. Weather can be chosen but not moved. Moving a box needs a short hold, as in build 1. LeetCode shows a dash.
- 14: LeetCode says "Not checked yet" and "Edit" once there is a user name.
- The public pages have "Open Daily" in the top bar, where it was a bar at the bottom.
- The bar under a pencil takes two lines when large text leaves too little room.

### Tested
172 tests, all pass. New ones, with real touches: a day tapped twice in months of four, five and six weeks; Back from every page by arrow and browser to the same place; events over several days, over the end of a month and a year, repeating, moving From; New type from an event and back; the LeetCode user name; files of build 1; every page at 360, 412 and 1100 px and with text at 150 %.
Dates were set by script, because the phone's own date picker cannot be tapped in a test. Typing in the forms was partly put in as a whole, not key by key.
Pictures: `daily-build-2/`, those of all pages in `daily-build-2/pages/`. A selection of them was looked at, not all.

What a finger reaches is 44 px high on these pages, except where the design draws things close together: days (31 px, 26 in a month of six weeks), exercise days, chips, joined boxes, symbols, the rows of 41 px on 14, 18 and 20, and the boxes of 11.

### Not tried
A real phone, Android's and the iPhone's keyboards and date pickers, Safari, Firefox, screen readers, GitHub Pages.

### Contrasts below 4.5, not changed
| Where | Light | Dark |
| --- | --- | --- |
| Grey text on the background, on its stripes | 3.7, 3.2 | fine |
| Grey text on the bars; days not done on Exercise | 4.4; 4.1 | fine; 4.3 |
| Placeholder and small icons on cards | 2.5 | 3.2 |
| Days of the months beside it | 1.7 | 2.1 |

### Tests changed, and why
- `test_browser_use`, `pages`, `public`, `offline`, `dashboard`, `pencil`, `writing`: other names, places and words on the new pages. Restore is on Backup; Look, Week starts on and Widgets have pages of their own; forms have Back instead of Cancel; all widgets but the weather are on from the start.
- `look.py`: 44 px and a contrast of 4.5 are no longer asked, because the design counts. Reach is tested in `test_browser_pages.py`.
- The test that a hidden type is left out of the dashboard is gone with `hideOnLock`. A long note in the dashboard is cut at the box instead of ending in dots.
- `test_publish`: greys are compared between `app.css` and `pages.css`; the comparison with `sizes.json` is gone with that file.
- `compare.py` leaves out what is wholly transparent, such as the date field that lies unseen over the drawn one.

### For the docs
- `plan.md`: build 2 of Daily is built on the laptop and waits for the owner's look on a real phone.
- `daily-build-2.md` says the boxes of 11 differ by up to 10 px; widths differ by up to 12.94 px.

## Build 3, 2027-01-02: Part A, the sign-in Worker and the test page
Brief: `docs/daily-build-3.md`. Written and tested on a laptop with stand-ins. **Never deployed, and never tried with Google, Drive, Cloudflare or LeetCode.** The three questions of Part A are open until the owner has tried it.

### Built
- `worker/index.js`: sign-in, tokens, disconnecting, and the two fixed LeetCode questions, with the routes of the brief.
- `worker/try.js`: takes in `index.js` unchanged and adds `/try/`.
- `worker/wrangler.example.toml`, `worker/wrangler.try.example.toml`. The owner's own copies, `.wrangler/` and `.dev.vars` are ignored by git.
- `tests/worker_case.py` runs the real Worker code in Chrome. `tests/test_worker.py` tests the Worker, `tests/test_browser_try.py` the page with its real headers, with a second Chrome in Cloudflare's place.

### Choices made here
- The fixed words after `#daily-error=`: `expired`, `refused`, `not-ticked`, `google`, `store`, `busy`, `setup`, `request`, `worker`.
- A state that was already used is not marked, because that would cost a write. Google's own code works only once, so the same way back gives no second connection.
- The challenge and the dates are sealed together with Google's token, and every entry is bound to its own place. A changed or moved entry is refused. States and stored tokens have different keys, both made from `STORE_KEY`.
- A new `STORE_KEY` makes all connections unreadable. Everyone then signs in again.
- The phone tries `/auth/finish` for up to 74 seconds, because the store can take a minute. For the first 2 minutes after connecting, "unknown" does not delete the phone's key.
- `/disconnect` deletes only what is there, so made-up keys do not use up the day's deletions.
- `/leetcode` gives `{status, bytes, data}`, and when it is refused `{error, status, bytes}`. The Worker names itself `Daily` to LeetCode and does not pretend to be a browser.
- If the answer to `/auth/finish` is lost on its way, the connection stays in the store unused and ends after 6 months. The phone has to sign in again.
- The store has a name of its own for each Worker, `inktop-daily-try` and `inktop-daily`, so that the two cannot be mixed up.

### Read in Cloudflare's and Google's documentation on 2027-01-02
- **Rate limiting:** the setting is `[[ratelimits]]`, from Wrangler 4.36, generally available since 2025-09-19, and counted for each Cloudflare location on its own. **No page that was read says whether the free plan has it.** It is switched on in both example files; the first deploy answers it. The Worker also works without it.
- KV on the free plan counts deletions on their own, 1,000 a day beside the 1,000 writes. So a sign-in costs 2 writes and 1 deletion.
- `wrangler secret put` deploys at once.
- `drive.file` is enough for Drive's `about`, and `fields` must be given.
- Withdrawing the permission ends it for all clients of the project, as the brief says.
- Whether two clients of one project see each other's files is not written there. It has to be tried.

### Not tried
- Everything real: Cloudflare, Google, Drive, LeetCode, a phone, the command-line tool, the two settings files.
- The LeetCode questions are written from what is known of its unofficial interface. HTTP 400 would mean that our question is wrong, not that the Worker is refused.
- The 10 ms of processor time on Cloudflare.

### For the docs
- `daily-build-3.md`, steps 3 and 7: both stores would be called `STORE`. Use `inktop-daily-try` and `inktop-daily`.
- `daily-build-3.md`, Limits: a sign-in is 2 writes and 1 deletion, counted separately.
- `daily-build-3.md`, Part A, step 1: Wrangler has to be 4.36 or newer.
- Privacy page, in Part B: the rate limit counts calls by internet address. Our code does not store it.
