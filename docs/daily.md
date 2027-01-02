# Daily and the lock screen

From the owner's ideas of 2026-12-27, details by the planning chat. All of this is **version 3**. Built so far: [build 1](daily-build-1.md), the phone app alone, whose look was not what the owner had
approved, and [build 2](daily-build-2.md) in the approved look, on the laptop only.

**The Kindle side: [daily-kindle.md](daily-kindle.md)**, its design, its order of building and the lock screen test.

**How it looks is in the [design](../apps/daily/design/README.md)**, approved by the owner on 2026-12-27. Where this page says something else about the look, the design is right.
"The owner" marks what the owner asked for; the rest can still change. Confirmed on 2026-12-27: no clock on battery, the exercise rule, separate folders for phone and Kindle
with only the phone's deployed, an example of the settings in the repository and the real ones private, totals from the owner's own expense app,
Old ticking cloth on the dashboard and in both apps, the home's wallpaper behind the clock while charging, Set as home and Set as
dashboard in the Gallery, Bill due as an event type, and the LeetCode question in full without a browser button.

Two things that share their data:
- the **lock screen**: a clock while charging, a dashboard otherwise;
- **Daily**: a small app for notes, exercise, calendar events, LeetCode and expense totals, on the Kindle and on the phone.

## Where the data comes from

| What | From |
| --- | --- |
| Clock, weekday, date, weather | What the [home](home.md) already has |
| Currently reading | The reader chosen in System. Title and percent, only read: KOReader's `.sdr` folder or Verso's `data/books/`, see [home](home.md#reading-progress-between-readers). |
| LeetCode | LeetCode's website, by user name only |
| Exercise, notes, calendar events | Daily |
| Expenses | `current_month_summary.json`, a small file that the owner's expense app writes to Drive. See [the expense app's file](#the-expense-apps-file) |

## Lock screen

### Charging
- Full screen and landscape (owner): the chosen clock style, large, with weekday, date and weather. Which side is up is a setting.
- Redrawn every minute, only where it changes, with a full refresh now and then.
- Behind it is the home's own wallpaper (owner), cropped to fill the landscape screen. It looks the same in
  light and dark mode, as on the [home](home.md). Clock, date and weather are white or black by the picture behind them, with a thin edge where it is mixed. Prepared once for each wallpaper and side, not at every redraw.

### On battery
The dashboard, portrait, from top to bottom:
1. Weekday, date and weather. No clock (owner): it would only be right at the moment of drawing.
2. Cards: LeetCode streak, Exercise streak, Currently reading.
3. One panel: this month's calendar with its marks, and Expenses beside it, today and this month.
4. Notes, in the space that is left.
5. "Last synced" with its time.

Redrawn when the Kindle locks, at midnight, and about every hour if the battery test allows it. Nothing is fetched only for a redraw when Wi-Fi is off.

### Look of the dashboard
For the lock screen on battery and for Daily, on the Kindle and the phone.
- Its own quiet background, not the wallpaper, so nothing clashes with the panels (owner). Works in light and dark.
- Greys, fonts, corners and stripes come from the [design](../apps/daily/design/README.md). It replaces the white and black panels with thick borders, the sheet on the stripes and the bar at the bottom
  of every page. Its screen 11 shows the dashboard small. In full size it is drawn in the Kindle's own design, approved by the owner on 2027-01-02, see [daily-kindle](daily-kindle.md#the-design).
- The background is **Old ticking cloth** by default (owner, 2026-12-27): stripes like old mattress cloth, a thick line between two thin ones, over the full height, on every page. Solid lines, no waves.
  - On the phone they are as in the design and do not get wider with the window. On the Kindle, at 1072 px wide, they repeat every 81.5 px: a thick line of 9 px, and a thin one of 3 px at 17 px to each side,
    measured from centre to centre, with one thick line in the middle of each gap between the 12 columns, the first at 128.5 px.
  - The stripes also run behind the date, the weather and "Last synced". If the Kindle shows that small text is hard to read there, leave them out behind it.
- **Another background** (owner): there is no choice in System. In the Gallery, a picture's menu has **Set as home** and **Set as dashboard**. The dashboard's picture is used on the lock
  screen on battery and in Daily on the Kindle.
  - Old ticking cloth is in the Gallery as a built-in picture, so it can be chosen again. It cannot be deleted. It is drawn, not stored, so it fits every screen.
  - A photo looks the same in light and dark mode. Text that stands straight on it is white or black by the picture.
  - If the photo is deleted or cannot be read, the stripes come back.
  - The phone app always has the stripes. No background is synced.
- The layout editor shows its column guides only while a widget is moved or resized, and they look different from the stripes.
- To test on the Kindle: whether thin, light lines and the many greys stay clean, can be told apart and leave no ghosts.
- These are the greys the eye sees. On the Kindle the display inverts everything in dark mode, drawn colours and pictures alike (measured on 2026-12-28), see [ui](ui.md#light-and-dark).
- Notes (owner): a solid dot in front, no numbers, wrapped, small but readable (33 px at 1072 px wide). Only open notes, in their order, as many as fit. A
  note that is too long for all the space ends with "...".
- Calendar and expenses always show the present month. The calendar here shows symbols only, never the names of events.
- A widget without data is left out or says so. Old data shows its age.
- Anyone can see a locked Kindle, so each widget can be left off the lock screen. See [Widgets](#widgets-on-off-and-arranged).

### Calendar widget
One drawing for the dashboard, Daily and later the home. On the home it is added from System, takes whole cells of the icon grid, and can change the month
(owner). On the dashboard it cannot.

## Daily
The same pages, look and settings on both sides (owner):
- **Kindle:** an ordinary Inktop app in our own window code. Our browser runs no JavaScript, and it must work offline, so it is not the phone's web app.
- **Phone:** a web app that can be installed (PWA).
- Both follow the [design](../apps/daily/design/README.md), with the same open fonts, DM Serif Display and Inter; Amazon's cannot be shipped. Greys and symbols stand in shared files that both read.
- Differences: the phone scrolls where the Kindle turns pages, and uses its own keyboard.

**Home** (owner): the same dashboard, drawn live. It is preview and menu in one: a tap on a tile opens its page. On the phone the same tiles are arranged for a narrow
screen: LeetCode and Exercise side by side, then current book, calendar, expenses and notes at full width.

| Page | What it does |
| --- | --- |
| LeetCode | Question of the day in full, see below; streak; solved by difficulty. On the phone a gear opens the page for the user name, and without a question that page opens directly. The Kindle only shows the name |
| Exercise | Streak, **Done today**, the last 30 days as a grid of dates, not a calendar; a tap on a day changes it. Best streak, this month, **Reset streak**, which asks first |
| Calendar | Change month, marks, a list of events with symbol and dates; a tap on a day shows only that day's; add, edit, delete, several days, repeat, own event types |
| Notes | A notebook page that is written on directly, without a form. Drag to reorder, Done, Archive with its own page, Delete, which asks first |
| Expenses | Today and this month, whether the connection works, file found, last entry, last fetch, **Sync now**. On the phone a gear opens **Where totals come from**: folder, file, Check connection, Use the defaults. The Kindle only shows the source. No graph and no list of entries |
| Sync and settings | Opens from the bar with "Last synced". The account, each service with its own time and health, **Sync everything**, **New code**; below it Widgets, the Kindle's dashboard, event types, look, week start, backup, About. On the Kindle the account is only shown |

Rules:
- **Exercise:** a missed day sets the streak to 0, but today counts as missed only when it is over. Reset starts counting again from today and keeps the history.
  Exercise has its own grid and puts no marks in the calendar.
- **Notes:** Done strikes the text through and keeps its place (owner). The dashboard shows only what is not done. The order is the priority.
- **Writing a note** (owner): tap a line and write. One dot for each note, in the margin left of the double line, none on its further lines, so a new note can be told from a long one. All dots look the same. Enter starts a new note.
- **Pencil** (owner): only on the note in use, not on every line, and there in place of the dot. It opens a small bar just under that note: Done (Not done on a finished note), Archive, Delete. For the last visible line the bar opens above it.
  The three lines at the right are only for dragging, and also show only there.
- **Event types** (owner): each has a name and one symbol, made and changed by the user. Symbols: solid and empty dot, triangle, square and diamond, plus, star. The example settings
  have neutral types only: Birthday (solid triangle), Bill due (solid square), Holiday (solid diamond), Appointment (plus), Trip (empty square). A user's own types are personal data, see
  [Settings](#settings).
- **No switch to hide a type on the lock screen** (owner, 2026-12-27). Every type shows there, as its symbol only, never with its name. Whoever wants none of it there switches the calendar off for the
  lock screen, see [Widgets](#widgets-on-off-and-arranged).
- **Events** can last several days, with From and To, and can repeat every month or every year. A day shows three marks at most; the list below shows all of them.
- **Expenses:** if the file's `today` is not today, today is 0. If its `month` is not this month, the month is 0 and the budget is unknown. The dates are compared with the date of the device that shows them.
- **The question in full** (owner): number, title, difficulty, acceptance, tags, description, examples, constraints. It scrolls by page on the Kindle. No button to open a browser.
  - At the end, small: how many people solved it, likes and dislikes, and similar questions with their difficulty, when there are any.
  - Hints are closed until tapped, one at a time. Not every question has them.
  - Pictures are shown in grey, scaled to the width, and fetched with the text so that they work offline. If one is missing, a line says so.
  - The text comes as a small piece of HTML. We draw only the tags we know and show the plain text of others; it is never run as a web page. Seen so far: `p`, `strong`, `em`,
    `code`, `pre`, `sup`, `ul`, `li`, `div`, `span`, `img`. Expect `ol`, `sub`, `table`, `b`, `i`, `u`, `br` and `a` too. `sup` must stay raised: 10 to the 4th is not 104.
  - Examples come in two forms: an older one with `pre`, a newer one with `div class="example-block"`. Constraints are a list after the bold word "Constraints:".
  - A question only for paying members has no text, hints or examples. The page then shows title, difficulty and tags, and says why.
  - The text and pictures belong to LeetCode. They are fetched for the owner and kept only on the devices, never in the repository, its tests or its pictures. Tests use a
    question we wrote ourselves.
- **LeetCode:** the user name only, never a password. Its interface is not official and may change; a failure keeps the last data and shows its age.
- **Health** is shown for every outside service: works, old, or failed with the reason in plain words.

## Widgets: on, off and arranged
Every widget can be turned off, and the dashboard can be arranged by dragging and resizing (owner). Nobody needs an expense app or a LeetCode account.

**On and off**, on the Kindle and on the phone, in a page **Widgets** that opens from Sync and settings. Each widget has two switches, named by the owner on 2027-01-02:
- **Enable tile.** Off: no tile, no fetching, no health warning, no question about an account. Its data stays and is back when it is turned on again.
- **Use on lock screen.** Off: still in Daily, but not where others can see it. This switch shows only while the tile is enabled; its setting is kept while the tile is off.
- The phone app still has the old names and always shows both. To change there.
- For someone new, everything is on except the weather, as in the design. LeetCode and Expenses then say what is missing: "Add your user name", "Not connected". On the lock screen Expenses and the weather start off.
- When a widget is turned off, the others in its row widen, and an empty row closes up.
- Weekday, date, weather and "Last synced" have fixed places. Of these only the weather can be switched off.

**Arranging**, on the phone:
- A grid of 12 columns with 18 px between them, inside side margins of 56 px, in the shape of the Kindle's screen (1072 px wide, scaled for others). Drag to move,
  drag a corner to resize. Widths:

| Widget | Columns |
| --- | --- |
| LeetCode, Exercise | 3 |
| Currently reading | 6; 9 or 12 when there is room |
| Calendar | 8 or 12 |
| Expenses | 4 or 12 |
| Notes | 12 or 6 |

- Each widget has a few fixed heights, in `apps/daily/shared/layout.json`. Notes takes the height that is left.
- Widgets never overlap; one that is in the way moves down. **Start layout** goes back.
- The editor is a live preview: the real data in the Kindle's shape, in light or dark. It is a draft until **Send**. The Kindle takes it at its next sync, and the phone then says
  "On the Kindle since 14:30". Before that it says "Waiting for the Kindle".
- The phone's own home has a fixed order, as in the design.
- A layout that is damaged, or has a widget the Kindle does not know, shows the start layout and says so.

The **Kindle** has only the switches and **Reset layout**, which asks first. Arranging there can come later, if the moving outline of the home's icons turns out quick
enough.

## Data
A Drive folder **Daily** with plain text files is the database (owner). There is no server that holds the owner's data.
- `phone.txt` and `kindle.txt`: each side writes only its own file and reads both. So neither can overwrite the other.
- One entry per line, as JSON: kind, id, time of the change, content. The newest change of an entry wins.
- A deleted entry stays as a mark, so that it does not come back from the other side.
- Clocks can be wrong. A new change always gets a later time than the newest one seen for that entry.
- The layout and the switches are entries like the others, so either side can change them and the newest counts.
- `config.json` holds the personal settings and is written only by the phone. The Kindle's own current book and similar go into `kindle.txt`, so the phone can show them.
- Everything works offline from a local copy, and syncs when Wi-Fi is on. A file is written under a new name first and then renamed.
- A line that cannot be read is kept and reported, never dropped in silence.
- A copy once a month, in the same folder.

## Signing in
Only the phone signs in to Google (owner). The Kindle is paired with it:
1. The Kindle asks for pairing. It gets a long secret, which it keeps, and shows a code of 8 characters without look-alikes such as 0 and O.
2. The owner types the code into the phone app, which is already signed in. The phone asks "Connect this Kindle?".
3. The Kindle, with its long secret, collects its own key. Both sides show the account.

- The code works once and for 10 minutes. The connection it makes stays until it is changed.
- **New code** on the Kindle (owner) asks first, then ends the old connection and shows a new code. Until the phone has accepted it nothing syncs, and the question says so. Notes
  and other data stay on both sides.
- **Disconnect** is on both sides. On the phone it is for a lost Kindle.
- A guessed code must never open anyone's data: the code alone gives nothing back, it only lets a signed-in phone share *its own* account. Tries are
  limited.
- The key and the long secret stay on the Kindle, under `/mnt/us/inktop/`. That drive can be read by any computer the unlocked Kindle is plugged into, so a lost
  Kindle can be disconnected on the phone. See [below](#set-for-the-sign-in-and-the-privacy-page) for how fast that works.
- Google's `drive.file` permission only: it covers files made by the owner's own apps in the same Google project, not the rest of the Drive.
- **The same setup as the expense app** (confirmed by the owner, 2026-12-27): the phone app is only a frontend on GitHub Pages, the data is in the owner's Google Drive, and a
  Cloudflare Worker does the sign-in. There is no other backend and no database of events or notes.
- The sign-in service is a small Cloudflare Worker that keeps Google's long-lived token. Confirmed by the owner: a second Worker, only for Daily, in the same Cloudflare account and the
  same Google project, so the live one of the expense app is not changed. Besides the sign-in it handles the Kindle's code and key, and asks LeetCode. Data does not pass through it, except the LeetCode answer for the
  phone, because LeetCode does not let other web pages ask it.

**The phone app also works alone** (owner):
- Without the Google sign-in the data stays on that phone. Signing in later uploads it. The app says that clearing the browser's data deletes it.
- Without a Kindle there is no clock, weather, Currently reading, Send to Kindle, or Kindle rows in Sync.

To take care of:
- The expense app's Worker is live and stays as it is. Ours is deployed by the owner.
- Withdrawing Google's permission may end the sign-in of every app in the same Google project, so also of the expense app. Disconnect in Daily deletes only our own keys
  and tokens, and never withdraws that permission.
- When the brief for the Worker is written: check the limits of Cloudflare's free plan in its documentation.
- To test first: whether the Daily app can see [the file the expense app made](#the-expense-apps-file), as both belong to the same Google project. The file is really written now, so this can be tried as soon as Daily has its sign-in.

## Books in progress
The owner's idea of 2026-12-27, for version 3; details proposed. One small text file on the Kindle lists the books being read. Three things use it: Currently reading on the
dashboard, Daily on the phone, and switching readers.

- File: `/mnt/us/inktop/state/reading.txt`. One line for each book, the last read first, with tabs between: path below `/mnt/us/books`, title, author, percent, page, pages,
  time last read, reader. What is not known stays empty. Tabs and line breaks in a title become spaces.
- It is written when a reader closes, and on lock if that costs little. Always a new file first, then renamed, so it is never half written.
- One small adapter for each reader. It only reads that reader's files and never writes them. If a reader changes its format, the old lines stay and nothing breaks.
  - KOReader: the `.sdr` folder beside the book, with `percent_finished`, `last_page` or `last_xpointer`, `summary` and the title in `doc_props`.
  - Verso, names read on the Kindle on 2026-12-27: `verso/data/books/<id>.json` has `progress` (100 is 1%), `position`, `page`, `page_total`, `finished`, `did_not_finish` and `last_opened`. Title, authors
    and path are not in it: they are in `verso/data/library.json`, under `books`, with the same `id`.
- A finished book leaves the list after 7 days.
- When switching readers it shows where the other one was: the page of a PDF exactly, an EPUB only roughly by its percentage. Moving the place itself, and highlights, is in
  [home](home.md#reading-progress-between-readers).
- It says what somebody reads, so it is personal: never in the repository, a log or a test, and it goes only to the owner's own Drive.

## Privacy and terms
Asked for by the owner on 2026-12-27. Part of the build that adds the Google sign-in, and online before the first real sign-in.
- Google asks every public app that is in production for a [home page and a privacy policy](https://support.google.com/cloud/answer/15549049). While its project is in testing, the sign-in
  [ends after 7 days](https://support.google.com/cloud/answer/15549945), so the project must be **In production**. `drive.file` is not a sensitive permission.
- Daily gets three public pages beside the app, readable without signing in: a home page that says what Daily is, a privacy policy and terms. The policy is linked from the home page, from Settings and from the
  README. The owner's two other apps are the model for the wording.
- **The policy says plainly:** what is kept on the phone, in the user's own Drive, in the Worker (only the sign-in and the Kindle's key) and on the Kindle; what LeetCode, GitHub and Cloudflare get to see; that
  nothing is sold, used for ads or read by anyone; how to disconnect and how to delete everything; and that Google's rules for its user data are followed.
- It also says that notes and calendar entries can contain health information, that they are treated like everything else, and that the lock screen shows symbols without names. It names no event type.
- The contact link is a setting, because other people run their own copy with their own Google project and Worker.
- The pages are built, apart from the sign-in, and must follow the points below.
- **One policy link for each Google project:** Daily shares the project of the owner's expense app, `expense-track`. Google's screen may therefore show that app's name. Proposed: its policy gets a short
  section that names Daily and links to Daily's policy. That is a change in another repository and **waits for the owner's yes**.
- Disconnecting in the expense app withdraws Google's permission for the whole project, so Daily may have to connect again. Daily then says so in plain words and loses nothing.

### Set for the sign-in and the privacy page
Set by the planning chat on 2026-12-27; the owner can change them. The privacy page says the same.
1. **The Worker's store:** Google's long-lived token is stored encrypted, with a key that is a secret of the Worker. Of the Kindle's key only a hash is stored. A connection that is not used
   for 6 months is deleted.
   - Our code logs nothing personal, and Cloudflare's stored logs are switched off in the Worker's settings file. They are
     [on for new Workers](https://developers.cloudflare.com/workers/observability/logs/workers-logs/), and they would hold the addresses that are called, also the one with Google's one-time code.
2. **Which account:** asked from Drive itself ([about](https://developers.google.com/workspace/drive/api/reference/rest/v3/about/get)), which Google allows with `drive.file`, so no other permission is
   needed. The address is kept on the phone and the Kindle, not in the Worker. To be tried in the sign-in build; the expense app does not do this.
3. **Monthly copies:** the last 3 are kept. So something deleted can stay in them for up to 3 months.
4. **A lost Kindle:** what is stored on it cannot be removed from a distance. Disconnect ends its key, so it gets no new access. Access it already has ends by itself after an hour at most, because
   Google's short tokens last that long. Cloudflare's store can also take [a minute or more](https://developers.cloudflare.com/kv/concepts/how-kv-works/) to know it everywhere.
5. **Delete everything:** one button on the phone, which asks first. It deletes the folder in Drive, the data on the phone and the connection in the Worker. **Only this phone** is a separate choice. The Kindle
   has its own **Delete Daily's data**, for its copy and its key.
6. **LeetCode:** the phone asks through the Worker, the Kindle asks directly. The user name is passed on and not stored in the Worker.
7. **What we promise:** whoever runs a copy holds a key that could technically open Daily's files. It is used only for syncing, and nobody looks at them. **The owner still has to confirm this promise.**
8. **The expense app's file:** whether Daily can read it with `drive.file` is still to be tested. The page must not say it as a fact before that.
9. **Terms:** for people old enough to have their own Google account. Changes show by the date and a note in the app. The code's licence is not chosen, and no country's law is named.

## Settings
Nothing that differs from person to person is in the code (owner). There are two kinds:

| | Build settings | Personal settings |
| --- | --- | --- |
| What | Worker address, Google client id, folder names, which widgets start on | LeetCode user name, look, week start, widgets, event types, weather place, where totals come from. Events and the layout are not in this file: they are data, like notes |
| Example in the repository | `.env.example` | `config.example.json`, neutral |
| The real one | `.env`, ignored by git; for the phone's deploy, GitHub Actions variables | Typed in the app or imported from a JSON file, then saved in the user's own Drive |

- Everything in the phone's build can be read by anyone who opens the site, also when it comes from a GitHub variable or secret. So personal settings are never built in.
- Secrets, such as Google's client secret, are only in the Worker.
- The account comes from the Google sign-in and is not a setting.
- The deploy stops with a clear message when a build setting is missing. A test fails when the build holds a value from a personal settings file.
- All names the phone app stores in the browser start with `inktop-daily-`. Apps on the same `github.io` address share that storage.

## In the repository
```
apps/daily/
  phone/     the web app, the only part that is deployed
  kindle/    the Inktop app and the lock screen's widgets
  shared/    data format, example settings, greys, symbols, sample data for tests
  design/    the approved design
```
- Self-contained, with its own tests. A GitHub Actions workflow deploys only `phone/` and the files of `shared/` that it needs. It starts by hand until the owner says go.
- Building, the preview and the tests use Python, not Node (owner, 2026-12-27), also in the workflow. The app stays JavaScript, so the tests run its real code in a headless Chrome.
- `design/` holds the approved design. It is never published.
- Tests: the same sample data through both sides must give the same result, and each page is compared with the design, measured.

## The expense app's file
**Built in the expense app on 2026-12-28,** in its own repository. Daily only reads the file and does not do so yet. Read in the expense app's code, its README and its tests, which all pass on a laptop; not looked at in a real Drive.

- Place: `current_month_summary.json` in the Drive folder `Expenses`, type `application/json`, beside the monthly CSV backups. Daily does not need the CSV files.
- Content, with invented numbers:
```json
{ "month": "2026-12", "currency": "INR", "budget": 30000, "monthTotal": 18450.5, "today": "2026-12-28", "todayTotal": 620 }
```

| Field | What it is |
| --- | --- |
| `month` | The month of the totals, `YYYY-MM`, in the phone's time zone |
| `currency` | The currency's code |
| `budget` | The month's budget, or `null` when none is set. What was left over from the month before is not in it |
| `monthTotal` | Everything entered for this month, also with a date that is still to come |
| `today` | The day the file was written, `YYYY-MM-DD`. It does not roll over at midnight |
| `todayTotal` | What was spent on that day |

- Amounts are plain numbers in whole units of the currency, with at most two decimals, not in cents or paise, and not text.
- **When it is written:** in the background after each change to this month's expenses or its budget, while the expense app is connected to Drive. A failed upload is tried once more after 30 seconds, then at the next change, when the phone is online again, or when the app opens. So on a day or in a month without a
  change the file is old and still right, with the rule for [Expenses](#daily).
- **Not in the file:** single expenses, names, tags, the time of writing and the last entry. For **last entry** Daily shows the file's change time from Drive, and calls it "last change" (proposed).
- **Enough for the design:** today, this month, file found, last entry and last fetch need nothing more. Two small additions would help later and are only proposed: `version`, starting at 1, so that a later change of the format is noticed, and `updatedAt`, the time of writing with its time zone, so that
  the Kindle still knows it from its own copy.
- **Name:** the design shows `totals.txt`. The real name above counts.
- **Finding it:** by folder and file name, not by a fixed id, because the expense app may make both anew. If there are several, the one changed last counts. **Where totals come from** starts with this folder and this name.
- **Reading it carefully:** a missing file, broken JSON, a missing field or a value that is not a number says "No totals yet" and never shows 0 as if it were true. Fields we do not know are ignored.
- **The budget** was not planned for Daily. Whether it is shown, such as "18,450 of 30,000", is the owner's choice; until then it is read and not shown.
- The real file is personal: never in the repository, a log or a test. Tests use invented numbers like those above.

## Order of building
The phone app comes first, because it needs no Kindle:
- [Build 1](daily-build-1.md): the shared part and the phone app alone. Built; the look did not match.
- [Build 2](daily-build-2.md): the approved look, and everything that works without a connection. Built on the laptop on 2026-12-29, not tried on a phone.
- **Build 3:** the Worker, Google sign-in, Drive, LeetCode and expense totals on the phone. [Brief](daily-build-3.md), in two parts; nothing built.

Then, or beside it, the Kindle: its steps are in [daily-kindle.md](daily-kindle.md#order), the lock screen test first. From the start the dashboard is drawn from a layout, not from fixed places.
Last, after those steps: the calendar widget on the home.

## Known and not known
- Known: the Kindle says when it locks and unlocks (`goingToScreenSaver`, `outOfScreenSaver`), its battery information has a "charging" field, and `powerd` has a setting
  for a timed wake-up.
- Known from a laptop on 2026-12-27: LeetCode answers for the question of the day and solved counts without signing in. For some accounts it refuses the calendar.
- Not known: everything in the [lock screen test](daily-kindle.md#lock-screen-test), and whether the Kindle itself can reach LeetCode and Google.
- Verso turns off Amazon's lock-screen part while it runs, so its own picture stays. That is a hint, not a proof, and its code may not be copied.

## To change elsewhere after version 2
- `files.md`: **Set as home** and **Set as dashboard** in the Gallery's menu, and the built-in picture.
- `dashboard.md`: this page replaces its layout and data table. The present preview in System stays until step 2.
- `ui.md`: the row Dashboard in the page layouts.
- `ideas.md`: the part Task app, including the Kindle's own Google sign-in, which is replaced by pairing.
- `plan.md`: steps 5 and 6 follow the order above.
- `decisions.md`: the owner's decisions above, once confirmed.
- `home.md`: the calendar widget on the grid.
- `credits.md`: the open font.
