# Test of version 2

Version 2 was tested on a laptop only. This tries it on a Kindle that has the first version, safest first. **Stop at the first step that goes
wrong**, use the way back, and write down which step it was.

## The way back, for every step
1. Tap **Close**, or the tile **Kindle** on Inktop's home. Amazon's home then stays until you tap Inktop again.
2. If that does not help: hold the power button for about 40 seconds. The Kindle restarts as the normal Kindle. Nothing of Inktop starts by itself.
3. To keep the home from opening at all: put an empty file named `DESKTOP_OFF` at the top of the Kindle's drive.
4. Back to the first version: step 2 below.

## 1. Backup
Turn Remote off, tap **Kindle home**, plug the Kindle in, and open a terminal on the laptop in the project folder. Set `K` to the folder where the
drive is mounted, and use the same terminal for all steps:

    K="/path/to/the/Kindle/drive"
    B="$HOME/kindle-backup-$(date +%F-%H%M)"
    cp -r "$K" "$B" && diff -rq "$K" "$B" && echo "Backup is complete"

**Should happen:** "Backup is complete". The backup holds your books and notes, so keep it out of the project folder. Do not go on without it.

## 2. Update
    ./laptop/install-home.sh "$K"

This also updates Files, the browser, the dashboard and Commands if they are there. Settings, links, wallpapers, keys and your own scripts stay.
**Should happen:** "The home is on the Kindle". In the drive's `documents`, the item Inktop Takeover is gone.
Eject, unplug, and **restart once** (hold power for about 40 seconds): the old version runs from memory until then.

**Way back to the first version:** plug in, then

    mv "$K/inktop" "$K/inktop-version-2" && cp -r "$B/inktop" "$K/inktop" && cp "$B"/documents/Inktop*.sh "$K/documents/"

Eject, unplug, restart. The folder `inktop-version-2` can be deleted when all is well.

## 3. First look
| Tap | Should happen |
| --- | --- |
| **Remote** in the library, then Close | As always. The window base below it changed, so look at this first |
| **Inktop** in the library | Nine small tiles, six across: Read, Browser, Files, Gallery, Terminal, Remote, then System, Settings, Kindle. No box behind clock and weather |
| Nothing, for 2 minutes | Only the clock changes, and nothing of the old time is left |
| The weather | A line "Updated ..." appears without a flash. A second tap hides it. After round 2 of the fixes nothing changes size |
| **System**, **About Inktop** | Battery, memory, space and the rows. About says Version 0.2 |
| **System**, **Reader** | Tap it until it says **Verso**, if you use Verso. The row is there only when both readers are installed |
| Dark mode on and off in Amazon's top panel, with the home open | One full refresh, black tiles. Failed on 2026-12-27: the wallpaper was a negative. After [round 2](fixes.md) it looks the same in both modes |
| The tile **Kindle**, wait a minute | Amazon's home, and it stays. Tap Inktop: it is back |

## 4. Always back to Inktop
In the first version the page once stood still for 25 seconds after the tap and then did not come back. This is the step that shows whether that is fixed.
1. Open and close, one at a time: Settings, Browser, Terminal, Remote, then Read with a book. **Should happen:** Amazon's home may show for about a
   second, then Inktop comes back by itself, once. After a reader it can take some seconds more. Try both readers if you have both.
2. Lock and unlock, on the home and inside a book. What was in front is in front again.
3. Restart, tap Inktop, and watch for a minute. It must open and stay.
4. With the home open, plug in the cable. Amazon's drive screen is not covered. Run `touch "$K/DESKTOP_OFF"`, eject, unplug. Inktop ends, and a tap on it says
   that it is switched off. Plug in again and delete that file.

**If it is stuck:** wait 30 seconds, then restart. **Way back:** `DESKTOP_OFF`, or step 2.

## 5. Clock and place
| Tap | Should happen |
| --- | --- |
| **System**, **Clock**, each of the four | A tick at once. After Back and Close, the home has that clock |
| **Classic** | Thin and thick letters, clearly different from Bold. If it says "font missing" or looks like Bold, note it |
| **System**, **Weather place**, **Change** | Type a town, Done, choose. The weather comes within a minute |

**Way back:** choose Bold; Weather place, Clear.

## 6. Moving tiles
Holding and dragging passed on 2026-12-27, with round 1 of the [fixes](fixes.md). A faint trace of the grid stayed after Done; that is in round 2.

1. Hold a tile for a second. Dashed outlines and **Done** appear, and no app opens.
2. Drag it to an empty cell and lift. **Please note: how fast does the outline follow the finger**, and do Amazon's own swipes (from the top or the edges) get in
   the way?
3. Drag it onto another tile: they swap. Tap a tile, then a cell: it moves without dragging. Done.
4. Close and open Inktop: the places are kept.

**Way back:** **System**, **Reset screen layout**.

## 7. Browser
| Tap | Should happen |
| --- | --- |
| **Browser** | Our browser: a search box and your saved links under Bookmarks |
| A saved link, then swipe left and right | The page turns. "Page 1 of ..." appears after a moment |
| The menu at the top right, **Open in Amazon's browser** | The same page there. Closing it leads back to Inktop |

**Way back:** `./laptop/uninstall-browser.sh "$K"`. The tile then opens Amazon's browser.

## 8. Gallery and Files
Copy two or three pictures you can spare, one of them a photo from a phone, into a new folder first: `mkdir "$K/inktop-test"`. Only use those for
Rename, Rotate, Move and Delete. **Deleting cannot be undone.**

| Tap | Should happen |
| --- | --- |
| **Gallery** | Your pictures by day, newest first. The phone's photo stands under the day it was taken. Note how long the first page takes |
| One picture, then swipe | The whole page, then the next one |
| Its **Menu**, **Rotate** | A turned copy beside it. If it fails, note the words |
| **Rename**, **Move or copy**, **Details** | As they say |
| Hold a test picture, tap a second one, **Delete** | It asks first and says how many. Only those go |
| **Set as wallpaper**, later **No wallpaper** | The home changes with it |
| **Files** | Folders say how many things they hold |

**Way back:** pictures from the backup; `./laptop/uninstall-files.sh "$K"`.

## 9. Find wallpapers
Needs Wi-Fi. In **Gallery**, tap **Find wallpapers**, read the line about what is sent, type a word such as `mountains`, Done.
**Should happen:** six small pictures, one after the other. A tap shows one large; **Save** puts it into `pictures`, **Set as wallpaper** also onto the home. Note how
long it takes, and any message.
**Way back:** Back. Delete saved pictures in the Gallery.

## 10. Dashboard and Commands
Both are in **System** now. **Dashboard** shows clock, weather, current book and month as a preview; lock the Kindle afterwards: Amazon's usual lock screen. In
**Commands**, **Show Inktop's logs** shows errors from the steps above.

## Uninstall
Tap **Kindle**, plug in, and run any of these. They ask before removing settings, wallpapers and saved links. Remote stays.

    ./laptop/uninstall-commands.sh "$K"
    ./laptop/uninstall-dashboard.sh "$K"
    ./laptop/uninstall-browser.sh "$K"
    ./laptop/uninstall-files.sh "$K"
    ./laptop/uninstall-home.sh "$K"

`inktop-test`, `pictures` and `inktop-version-2` are yours to delete.

## What to tell Claude Code
Which step, what you tapped and what you saw. After a problem, the file `inktop/home.log` on the drive helps: the home writes it when it ends. Lines with "slow:" or
"stood still" matter most. Before a restart, open System, Commands, **Show Inktop's logs** if you still can, because a restart deletes the other logs.
