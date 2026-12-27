# Building the home

The build plan for step 2 of the [plan](plan.md). What the home looks like and does is in [home.md](home.md); the window rules are in
[ui.md](ui.md). Written by the planning chat on 2026-12-26. Numbers marked * are starting guesses; change them after measuring.
**Parts 1 to 5 are built and pass on a laptop (2026-12-27).** Part 1 also ran on the Kindle. Next:
[morning-test.md](morning-test.md) on the Kindle, then part 6.

Start one part at a time. Stop after each, write the results in `build-log.md`, and wait for the owner.

| Part | What | Runs on the Kindle as |
| --- | --- | --- |
| 1 | Takeover test | A throwaway script, deleted afterwards |
| 2 | The page: wallpaper, clock, date, tiles | Inktop in the library; Amazon's home is still the home |
| 3 | The icons open their apps | The same |
| 4 | Takes the place of Amazon's home, with a way back | In charge until the next restart |
| 5 | Weather and the System page | The same |
| 6 | At least five days of normal use | The same |
| Later | Opening at power-on (2c) | Not part of this plan. Only on the owner's go |

## Before part 1
- Remote's open tests are done, above all over Wi-Fi: SSH is how the home is watched and repaired while it is being tested.
- Remote's work is committed by the owner. The home uses the same `kindle/inktop/ui/ui.lua`, so two sessions must not work at once.

## Rules for every part
- Amazon's home stays installed and running. Never stop, patch or delete it.
- Nothing starts at power-on. A restart (hold power about 40 seconds) always gives the normal Kindle.
- Runs from a copy in `/tmp`, like Remote's page. It keeps nothing open on the drive, and writes nothing there while a computer has it.
- **Draws nothing unless it is in front.** KOReader draws straight to the screen, so a clock redrawn behind it could appear on top of a
  book. The same goes for the lock screen.
- Waits for system events instead of asking again and again. No work while the Kindle sleeps.
- Test on the laptop first. Ask the owner before copying to the Kindle.
- Screens use `ui.lua`, not GTK directly. Add only what the home needs: a picture behind the page, a grid of tiles, large text.

## Part 1: takeover test
**Ran on 2026-12-26: our page comes back by itself.** The measured facts are in
[device.md](device.md#apps-coming-and-going-measured-in-the-takeover-test). Part 4 goes ahead as planned; the owner accepts the speed.
Sleep and wake passed. Not tried: the last version with KOReader, plugging in the cable, Amazon's own windows and Remote's popup over
our page, three times for each case, battery use.

Goal: find out how our window gets back to the front. If this fails, part 4 changes, so nothing is designed around it before.

A plain page stands in for the home. First log what happens, without reacting; then try to come back.

**Ways to notice, simplest first**
1. An event from `com.lab126.appmgrd` (`appActivating` is reported by another project on newer firmware).
2. Asking `appmgrd` which app is in front. Only if there is no event, slowly, and with its battery use measured.
3. Only for apps our home started itself: waiting until their process ends.

**Known from KOReader's own start script:** while it runs it pauses the window manager (`awesome`), and as its last step it asks
`appmgrd` to open Amazon's home. So do nothing while KOReader runs, and come back
after Amazon's home has opened, not in a race with it.

React only to Amazon's home. Find out whether its library, the store or a book can be told apart from it.

**Try each of these, three times**

| Case | Wanted |
| --- | --- |
| Close KOReader, kTerm, Amazon's browser, Settings | Our page comes back |
| A clock on our page changes while KOReader shows a book, and while the lock screen shows | Nothing of it appears there |
| Press Home inside the browser and Settings | Our page comes back |
| Sleep and wake, from our page and from an app | What was in front is still in front |
| Plug the cable into a computer, eject, unplug | Amazon's USB screen is not covered; our page comes back after |
| Open Amazon's home on purpose | It stays, when the takeover is paused |
| Amazon's own windows: Wi-Fi password, keyboard, alerts, the top panel | Never covered |
| Remote's approval popup while our page is in front | Shows on top, and its buttons work |
| Remote on while our page is in front | The Kindle stays awake |

**Write down for each:** which signal came, how long until our page shows (target 2 s), whether Amazon's home flashes first, and any
touch that reaches the wrong app. Also the available memory with our page and each app open.

**Then decide with the owner**

| Result | Part 4 becomes |
| --- | --- |
| It always comes back | As planned |
| It comes back, but Amazon's home flashes first | As planned; the owner says whether the flash is acceptable |
| It comes back only from apps our home started | Takeover for those; elsewhere Home shows Amazon's, and Inktop is one tap away |
| It covers Amazon's own windows, or is unreliable | No takeover. The home stays a page opened from the library, and we look for another way |

Clean up: remove the test from the Kindle.

## Part 2: the page
- Layout. Places are on the whole 1072x1448 screen; subtract where the page starts (0,101 on this Kindle). Sizes go in the style file
  and scale from the real screen.

| Piece | Size | Place |
| --- | --- | --- |
| Clock, 24-hour, `13:47` | 150 bold | Left edge 56, middle at 190 |
| Date, `Saturday, 26 Dec` | 38 | Left edge 56, middle at 306 |
| Temperature (part 5) | 96 bold | Right edge 1016, middle at 186, its picture to the left |
| Weather in words, today's lowest and highest | 34 | Right edge 1016, middle at 262 |
| `Updated 13:30` | 26 | Right edge 1016, middle at 306 |
| Tiles | 222x214, 24 apart, corner 18, border 3 | Block centred on 536, 724. Two rows start at 498 and 736 |
| Picture in a tile | 110 | Its middle 86 below the tile's top |
| Name in a tile | 29 bold | Its middle 172 below the tile's top |

- Wallpaper: the file named in the settings, from `/mnt/us/inktop/wallpapers/`. Scale it once, keep the result in `/tmp`, line its top
  up with the top of the page. A missing, broken or huge file gives a plain white page that looks finished,
  never a crash.
- White panel behind clock and weather when the picture there is dark. Judge the picture as it is shown on the screen, when the
  wallpaper is loaded and again when dark mode changes.
- Dark mode: the wallpaper keeps its own look while text, tiles and panel invert. So the text turns white over Ridges' light sky, and
  clock and weather need the panel there.
- The clock is a separate file that only gives the time text and draws in a given box, so the dashboard can use it later. It changes
  on the full minute, redraws only its own box, and does nothing while asleep or while another app is in front.
- Tiles show the pictures from `docs/design/icons/`. They come from the app files in part 3; until then, tapping one only inverts it.

**Done when:** it looks right with Ridges, with a dark picture, without a picture, and in dark mode; only the clock's box changes each
minute; it opens in 2.5 s or less; and it uses under 30 MB with the wallpaper.

## Part 3: icons and apps
- One small file per app in `/mnt/us/inktop/apps/`, so each app can be installed and removed by itself. It holds: name, picture,
  command, order, and a file that must exist. It is plain text, read line by line, not run as a script.
- Only that folder is read, because the commands run as root. An app whose file is missing gets no tile. A file with a mistake is left
  out and logged; the rest still shows.
- An update replaces only Inktop's own app files and leaves the owner's.

| Tile | Opens | To check |
| --- | --- | --- |
| Read | KOReader's own start script | Comes back afterwards |
| Browser | Amazon's, with `https://lite.duckduckgo.com/lite/` as the first page, until ours works | |
| Terminal | kTerm, the way its library item does | |
| Remote | Remote's page | Closing it shows the home |
| System | Our System page | Part 5; no tile until then |
| Settings | `app://com.lab126.booklet.settings` | |
| Kindle home | `app://com.lab126.booklet.home` | |

- Pictures: the 14 line drawings in `docs/design/icons/`, made for Inktop: seven for the apps and seven for the weather. Prepare them
  in the size needed. Draw them in the text colour, on a tile or on the wallpaper. No artwork from Amazon or other projects.
- A tap inverts the tile at once and further taps are ignored until the app shows, or for 10 s. If it is not in front by then, a problem
  popup says so.
- Started apps do not depend on the home: if the home stops, they keep running.

**Done when:** every tile opens its app five times in a row, a wrong app file hides only that tile, a new app is added with one file and no
code, and memory has not grown after opening 20 apps.

## Part 4: in place of Amazon's home
Built as part 1 showed, and kept separate from the page, so that the home also works opened by hand without it. Until the next restart.
It has its own switch, the library item **Inktop Takeover**, off after installing:
- A small background script starts the home, notices when it should come back, and restarts it if it dies.
- Tapping **Inktop** in the library starts it, or ends a pause. A second tap never starts a second copy.
- **Kindle home** pauses it until Inktop is tapped again.
- It never comes to the front while KOReader runs, a computer has the drive, the Kindle sleeps, or an Amazon window needs an answer.

**Ways back, all tested on the Kindle before the owner uses it daily**

| Way | Must do |
| --- | --- |
| Kindle home tile | Amazon's home shows and stays |
| Home crashes twice in 10 minutes | It gives up, Amazon's home shows, the reason is in the log |
| `DESKTOP_OFF` at the top of the drive | The home does not start; if running, it stops at the next return |
| Stopping it over SSH | One command, `home.sh off` |
| Restart | The normal Kindle |

- `laptop/install-home.sh` and `laptop/uninstall-home.sh`, separate from Remote's. Uninstall leaves wallpapers, the owner's app
  files and settings unless asked, and removes everything else.

**Done when:** every case from part 1's table and every way back passes three times on the Kindle.

## Part 5: weather and System
**Weather**, as in [home.md](home.md#weather).
- First check on the Kindle: does its own `curl` make a secure connection to Open-Meteo? If not, report before trying anything else.
  Never turn certificate checks off.
- The place is in `/mnt/us/inktop/settings.conf` as latitude and longitude, rounded to one decimal (about 11 km) before sending. The
  install script asks for it on the laptop. Without a place, there is no weather on the home.
- Ask for the temperature now, the weather code, day or night, and today's lowest and highest.
- A separate short process that gives up after 10 s and never holds up the home. At most once an hour, only if Wi-Fi is already on, and
  it never wakes the Kindle. Tapping the weather asks again.
- There is no moon picture: Clear at night uses the sun.
- Shows a picture and a word: Sunny or Clear, Partly cloudy, Cloudy, Fog, Drizzle, Rain, Snow, Storm. Drizzle uses the rain picture.
- The time of the last result is always shown. After 12 hours, or without any result, the space is empty.

**System**, a page that only reads: battery and whether it charges, free storage, available memory, the largest running programs, Wi-Fi,
Inktop's version, and the credit for Open-Meteo.

**Done when:** weather shows on home Wi-Fi, stays with its time when Wi-Fi is off, disappears after 12 hours (tested with a changed
time stamp), a broken answer changes nothing, and System's numbers match the commands over SSH.

## Part 6: several days of normal use
The owner uses it for at least five days, because this decides whether it may start at power-on. Files may be started meanwhile.
- Compare the battery over one night asleep with the home on, and one with it off: at most 2 points worse.
- The log notes starts, returns, crashes and memory once an hour while awake. It is kept small and holds no private details.
- Look out for: old picture traces on the screen (then add a full refresh now and then), a wrong clock after sleep, slower opening, the
  Kindle restarting by itself.

**Done when:** the battery limit holds, no crash that needed a restart, no lost touches, memory does not keep growing, and the owner says it is good. Only then talk
about power-on.

## Prompt for Claude Code
Change the number for each part:

> Read docs/home-plan.md, docs/home.md, docs/ui.md and docs/device.md. Do part 1 only. Test on the laptop first and ask before copying
> anything to the Kindle. Write what passed, failed or was not tested in docs/build-log.md, then stop. Don't commit or push.
