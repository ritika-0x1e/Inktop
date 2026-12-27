# Fixes from testing
Faults found on the Kindle, fixed apart from the versions. The builder works in the folder and on the branch named in [plan.md](plan.md#three-tracks), logs in `docs/build-log.md`, and does only the
newest round. Laptop only: nothing goes to the Kindle.

## Round 1, from version 2, 2026-12-27
Working on the Kindle, tried by the owner: closing Remote's page, Amazon's home and back, Verso and back. In the log of the first 47 minutes: no crash, and every return worked.

### 1. Holding an icon opens it (first: nothing that needs a long press works)
- **Seen by the owner:** a held icon opens while the finger is still down, so tiles cannot be moved. The long presses in Files and the Gallery use the same code.
- **Cause, read in the Kindle's own log during such a hold:** the Kindle sends more than a computer does.

  | Time | What the Kindle sends |
  | --- | --- |
  | 0 | button 1 down |
  | 0.50 s | button 9 down and, 0.1 ms later, button 9 up. That is its own sign for "held" |
  | 3.14 s, finger lifted | button 1 up |

  `ui.lua` does not look at the number of the button. It takes button 9 for a new touch and its end, which is a tap, 0.1 s before our own long press would have begun at 0.6 s.
- A quick tap comes as button 1 down and up together, 0.1 to 1.4 ms apart, in the same log.
- **Rule:** only button 1 is a finger, in both the press and the release. Every other number is ignored and changes nothing: not the pressed button, the timer, a drag or a swipe.
  Our own timer stays, so it works the same everywhere.
- **Also:** a hold that is given up because the finger moved must not become a tap when it lifts.
- **A second way without a hold:** **Arrange icons** in System, beside Reset icon layout. It goes to the home with the outlines and Done.
- **Test, in the order and times of the table,** with a real button 9 in the nested screen: on a tile, in Files and in the Gallery. The long press begins once, no app opens, and after it a drag
  and a lift work. Also a quick tap with 0.1 ms between down and up, and other buttons (2 to 9) alone, which do nothing.
- **Only the Kindle can show** whether the finger's movement still arrives after button 9. If not, a tap on the tile and a tap on the new place still move it.

### 2. Two GTK warnings at the start
- **Seen in the log:** Amazon's home opened 0.4 s before our page was made. `front.lua` then asked for the front, and `window:raise` hid and showed a window that did not exist yet
  (`gtk_widget_hide` and `gtk_widget_show`: `GTK_IS_WIDGET` failed). The home opened normally.
- **Rule:** nobody asks for the front before the page exists. What was asked for in that time is done once, when it does.
- **Test:** Amazon's home opens before, during and after the page is made. No warning in the log, the page is in front once.

### 3. Remote's page works too much while it is in front
- **Seen:** 21 s of processor time in under 5 minutes, about 7%, with nothing changing. It looks for news every second, and each look costs far too much.
- **Rule:** while nothing changes it does almost nothing: first look whether the state file is another one than before, and ask for the Wi-Fi's name less often. A real change still shows within
  2 seconds, and "Turns off at" and the 30 minutes stay right.
- **Test:** processor time of the page over 30 s with nothing changing, against a limit; every state still shows; the end of a monitor that died is still noticed.

### 4. The screen flashes several times when Verso closes
- **Seen by the owner, and read in the log** of three times that Verso closed:

  | Verso ran for | Our page asks for the front | It is in front | Asked |
  | --- | --- | --- | --- |
  | 378 s | 0.5 s and 3.6 s after Amazon's home had opened | after 3.6 s, covered again at once, back 0.2 s later | twice |
  | 63 s | 0.5 s and 3.4 s | after 3.4 s, covered again at once, back 0.2 s later | twice |
  | 7 s | 0.1 s | after 0.8 s | once, and drawn once more 2.2 s later |

- **Cause:** when Verso closes, the window manager is busy for about 3 s and answers late. Our first request is still waiting when the second is sent. Then both are carried out, one after the
  other, and each hides and shows the page. The third time shows the other fault: a full second drawing of a page that was already right.
- **Not ours:** the picture that Verso puts back, the status bar, and Amazon's home drawing itself.
- **Rule 1:** after a request, wait for its answer, which is the page being shown, before the next one. Ask again only when it was answered and the page is covered, or after 6 s without an answer. The
  other limits in `front.lua` stay, and coming back after Amazon's home and other apps must not get slower.
- **Rule 2:** no second full drawing when the page has been drawn in full since the reader ended. When that is not sure, draw: a book left on the glass is worse than a flash.
- Write each request, its answer and each full drawing into the log, with time and reason.
- **Test:** a window manager that answers after 0.1, 3 and 8 s, and Amazon's home that opens at once, late, or not at all. One request when it is answered within 6 s, one full drawing, and the
  page is right each time.

### 5. The Gallery shows pictures that are not the owner's
- **Seen by the owner:** a book's cover is in the Gallery, and both wallpapers are there twice.
- **Cause, read on the Kindle:** the Gallery looks through every folder that Files shows. The cover comes from `verso/data/covers/`; Verso also keeps one in `verso/cache/`. The second pair of
  wallpapers is in `inktop-version-1/wallpapers/`, the old version that was kept beside the new one, with the same checksums. kTerm's folder has 93 pictures of keys as well.
- **Rule:** the Gallery shows only pictures from a list of folders, not everything except some.
  - Always: `inktop/wallpapers` and `pictures`, with their subfolders, and screenshots in the top folder of the drive (`screenshot*.png` there, nothing else in that folder).
  - Added by the owner: in Files, the menu of a folder has **Show in Gallery**, and for one that was added **Remove from Gallery**. The Gallery's menu lists the added folders, with Remove.
  - Kept in `settings.conf` as `gallery_folders`, so an update keeps it. A folder that is gone is skipped without a message.
  - Never, also not below an added folder: hidden folders, `.sdr` folders, `system`, `documents`, `books`, the folders of readers and other programs (`koreader`, `verso`, `kterm`, `kmc`, `libkh`,
    `extensions`), and old versions of Inktop. In Files these have no Show in Gallery.
- **The same picture twice** in the allowed folders is shown once: same size first, then the same checksum. The one in `inktop/wallpapers` is shown, else the oldest. Delete says when there are more
  copies, and deletes only the one shown.
- Pictures saved from the browser or found with Find wallpapers must land in an allowed folder, so that they appear.
- Nothing is deleted or moved by this fix.
- **Test** with a pretended drive that has all of the above: covers, `.sdr`, an old version, double pictures, a screenshot in the top folder and one elsewhere, an added folder, a removed one, a
  missing one, and an added folder with a reader's folder inside.
- **Old versions:** an install that keeps the old version puts it in `inktop/old/`, where no app looks. This is done by whoever installs; the install script needs no change now.

## Later rounds
New faults are added here by the planning chat.
