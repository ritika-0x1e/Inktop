# Dashboard

A lock-screen wallpaper with widgets on it. It is part of the Kindle side of Inktop, not a feature of the task app.
The preview in System is built and tested on a laptop, **not yet tried on the Kindle**. Nothing is on the lock screen yet.
What comes next, for the lock screen and its widgets, is in [daily.md](daily.md) and [daily-kindle.md](daily-kindle.md). Where this page differs, they count: on battery the locked Kindle shows no clock.

## Where each widget gets its data

| Widget | Comes from |
| --- | --- |
| Clock and date | The Kindle |
| Calendar, an ordinary month view | The Kindle |
| Currently reading | KOReader |
| Events and marks on the calendar | The task app |
| Notes, expenses, LeetCode and similar | The task app |

- The clock is built now, with the [home screen](home.md), as one reusable piece that both use. In version 2 it has four
  styles; the one chosen in System counts for both.
- A sleeping Kindle redraws only now and then, and how often is not known yet. So the lock screen must not promise the right minute: until that is
  measured, a clock there says when it was drawn, such as "at 10:26", in every style. That is not built, as nothing goes to the lock screen yet. The preview in System shows the present time.
- The task app does the Drive sync. The dashboard asks the app for data and never talks to Drive itself.
- It follows the Kindle's light or dark mode, like every Inktop screen: white on black in dark mode. See [ui](ui.md#light-and-dark).

## First version: only the picture
Set by the planning chat, 2026-12-26. It is **not** put on the lock screen yet.
- One script draws a 1072x1448 grey picture into a file: the home's clock and date at the top, the month as a calendar with today marked,
  and the current book with title, author and how far. White page, the home's look, no wallpaper behind it.
- The current book comes from KOReader's own history and book settings, only read and never run as a program. Books marked finished or on
  hold don't count. No book found: leave the widget out. Where KOReader keeps this was written from memory, so check it on the Kindle.
- The week starts on Monday; `week_starts=sunday` in `inktop/settings.conf` changes it.
- An icon is not needed. It is shown from the System page, row **Dashboard**.
- Next, on the Kindle: how to show it on the lock screen, how often it may refresh, and the battery cost.

Version 2 has a new layout, over the wallpaper and with the weather: see [ui](ui.md#page-layouts-for-version-2). Its preview stays a row in System; see [home](home.md#version-2-from-the-owners-test-on-2026-12-27).

## Proposed, not decided
- The app keeps its latest data in files on the Kindle, in one simple documented format, and the dashboard reads those. That way
  it works offline and while the app is closed.
- If an app is missing, its widget is left out and the rest still shows.

## To test on the Kindle
- Showing our own picture on the lock screen with this firmware.
- A sleeping Kindle does not redraw. A lock-screen clock that stays right means waking the Kindle regularly, and what that costs
  in battery is unknown.
- Reading the current book from KOReader.
