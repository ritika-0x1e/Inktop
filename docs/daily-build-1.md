# Daily, build 1: shared parts and the phone app alone

**Finished. Do not build from this page:** its look, its sizes and its pages are replaced by the [design](../apps/daily/design/README.md) and [build 2](daily-build-2.md).

For the builder. Asked for by the owner on 2026-12-27; details by the planning chat. The whole design is [daily.md](daily.md); where this page is narrower, this page counts.

**In this build:** the shared data format and the phone app working by itself.
**Not in it:** Google, the Worker, LeetCode and expense data, any Kindle code, the lock screen, deploying.

## Rules for this build
- Work only in `apps/daily/`, plus the one file `.github/workflows/daily-phone.yml`. Another Claude Code session may be working on Remote, in `kindle/`, `laptop/`, `tests/` and `docs/`.
- Log in `apps/daily/BUILD-LOG.md`, not in `docs/build-log.md`. What is wrong in a doc goes there too, under "For the docs".
- Do not run `tests/run-all.sh`: a busy laptop disturbs the other session's tests.
- No commit, no staging, no `sudo`, nothing copied to the Kindle. Invented, neutral test data only; nothing personal, also not from other folders on this laptop.
- Do not stop after each part. Ask only when something blocks you that this page and daily.md do not answer.

```
apps/daily/
  phone/     the web app, the only part that is ever published
  shared/    data format, rules, example settings, sizes and symbols, sample data
  kindle/    only a short README: comes later
  tests/     tests and pictures.  BUILD-LOG.md and .gitignore stand beside these folders
```

## 1. Shared
- **Data** as in [daily.md](daily.md#data): plain text, one JSON entry per line, one file per writer, each entry with kind, id, time of change and content. The first line has the
  format's version. A newer version than the app knows is not touched, and the app says so.
- **Merging** two writers' files as pure functions: the newest change wins, deletes stay as marks. Equal times must give the same result on both sides, whichever file is read first.
  A new change is always later than the newest one seen for that entry, also when a clock is wrong. Damaged lines are kept and reported.
- **Rules** as pure functions: streak, best streak, repeats, order of notes, marks of a day. Dates are calendar days in local time, never moments, so a time zone does not shift them.
- **Settings:** `config.example.json` with neutral event types: Birthday, Bill due, Holiday, Appointment. The real `config.json` is ignored by `apps/daily/.gitignore`.
- **Layout** of the 12-column dashboard, with the widths from [daily.md](daily.md#widgets-on-off-and-arranged), and a check that rejects a damaged one.
- **Sample input with the expected output** as files, so that the Kindle's side, in another language, can later pass the same tests.

## 2. The phone app
- Plain HTML, CSS and JavaScript. No framework, no build step. Can be installed, works offline.
- Data in IndexedDB. Every stored name starts with `inktop-daily-`, also caches: other apps share the same address.
- **An update never mixes old and new files:** the service worker loads a complete new version first and changes over in one go, at the next opening.
- A strict content security policy: no other sites, no inline scripts. Text typed or imported is put in as text, never as HTML.
- If storage is full, blocked or fails, say so and keep what was typed on the screen.
- It must work under a sub-path such as `/Inktop/`, and with the browser's own back button.

## 3. Pages
**Home.** The dashboard for a phone: weekday and date, then Exercise, calendar, notes. No clock, weather or current book while no Kindle is connected. LeetCode and Expenses are off at first;
turned on, their card says "Not connected yet", and their page says what is missing. "Last synced" becomes "On this phone only".

**Notes.** Lined paper. A pencil in the left margin, where the whole margin beside the note can be tapped, opens a bar under the note: Done or Not done, Edit, Archive, Delete, which asks. On the last visible line it opens above.
Drag handle on the right, also usable with a keyboard. Long notes wrap. Archive has its own page, with Put back and Delete.

**Exercise.** Streak, Done today, the last 30 days as a grid of dates; a tap changes a day. Best streak, this month, Reset streak, which asks and keeps the history. Today breaks the streak
only when it is over. A future day cannot be marked.

**Calendar.** Change month; the week starts on Monday, with a setting. Up to three marks a day, all events in the list below. Add, edit, delete.
- Repeat never, every month or every year. An event on the 31st falls on the last day of shorter months; one on 29 February on 28 February in other years.
- Own event types: a name and one symbol out of solid and empty dot, triangle, square and diamond, plus, star. **Hide on lock screen** per type, on at first for types the user makes. Deleting a type
  that is in use asks what happens to its events.

**Settings.** Widgets on and off. Light, dark, or as the phone. Import and export of the settings file. **Back up** and **Restore** of all data as one file: Restore shows what is in it first and merges,
it never throws away what is there.

**Dashboard editor.** The Kindle's shape, 1072x1448, as a live preview with the phone's data. Hold to move, drag a corner to resize, turn off, bring back, Reset. Rules in daily.md. It is
saved as a draft. **Send to Kindle** is shown but not active, with "Connect a Kindle first".

## 4. Look
Black, white and greys only. [Old ticking cloth](daily.md#look-of-the-dashboard) behind every page; pages other than the home have one solid sheet on it. Panels solid white with a black
border, or black with a white one. Earlier pictures are in `~/Desktop/P/inktop-night/design/daily/`; they are older than the stripes and some choices, so this page counts, not they.

Sizes for a drawing 768 px wide, so half of it in CSS px at 384. Scale with the width, and keep text readable when the phone's text size is larger.

| What | Size | | What | Size |
| --- | --- | --- | --- | --- |
| Weekday | 84 | | Panel heading | 32 |
| Date | 36 | | Calendar digits | 36 |
| Side margin | 36 | | Marks | 20 |
| Gap | 20 | | Notes | 33 |
| Card border, corners | 3, 18 | | Card label, number | 32, 62 |
| Stripes repeat every | 65 | | Anything to tap, at least | 88 |

| | Base | Stripes | Secondary text | Lines |
| --- | --- | --- | --- | --- |
| Light | `e6e6e6` | `bdbdbd` | `444444` | `999999` |
| Dark | `222222` | `4c4c4c` | `bbbbbb` | `777777` |

Font: the phone's own, or [Inter](https://github.com/rsms/inter) with its licence file (SIL Open Font License 1.1) if it is stored in the app. Take it only from its official GitHub release,
if the owner's prompt allows the download; otherwise use the phone's own font and do not wait.

## 5. Publishing, prepared but not used
`.github/workflows/daily-phone.yml` publishes only the phone app and what it needs from `shared/`, after the tests pass. It starts **by hand only**. The automatic start on changes in `apps/daily/phone` or
`apps/daily/shared` stands in it as a comment, for when the owner says go. It never publishes `config.json`, tests or logs.

## 6. Tests
- Without a browser: merging (conflicts, deletes, equal times, wrong clocks, damaged lines), streaks, repeats, midnight, time zones and summer time.
- In a browser at 360 and 412 px wide, light and dark: every page, an update from an older version, offline, text that looks like HTML, export and restore on an empty app.
- A check that the files to publish hold no personal settings and ask no other site.
- Pictures of every page, light and dark, in `~/Desktop/P/inktop-night/screens/daily/`. Look at them.

**Done when** every page can be used in the laptop's browser at phone size, all tests pass, the pictures are made and looked at, and the log says what was not built and what was not tried on a
real phone. End with the list of files and a suggested commit message.
