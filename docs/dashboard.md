# Dashboard

A lock-screen wallpaper with widgets on it. It is part of the Kindle side of Inktop, not a feature of the task app.
**Nothing here is built yet.**

## Where each widget gets its data

| Widget | Comes from |
| --- | --- |
| Clock and date | The Kindle |
| Calendar, an ordinary month view | The Kindle |
| Currently reading | KOReader |
| Events and marks on the calendar | The task app |
| Notes, expenses, LeetCode and similar | The task app |

- The clock is built now, with the [home screen](home.md), as one reusable piece that both use.
- The task app does the Drive sync. The dashboard asks the app for data and never talks to Drive itself.
- It follows the Kindle's light or dark mode, like every Inktop screen. See [ui](ui.md#light-and-dark).

## Proposed, not decided
- The app keeps its latest data in files on the Kindle, in one simple documented format, and the dashboard reads those. That way
  it works offline and while the app is closed.
- If an app is missing, its widget is left out and the rest still shows.

## To test on the Kindle
- Showing our own picture on the lock screen with this firmware.
- A sleeping Kindle does not redraw. A lock-screen clock that stays right means waking the Kindle regularly, and what that costs
  in battery is unknown.
- Reading the current book from KOReader.
