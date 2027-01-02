# Files

A file manager for touch that can grow. Step 3 of the [plan](plan.md). Built and tested on a laptop on 2026-12-27, **not yet tried on the Kindle**.

## Small core, everything else is an action
The core is fixed: browse, open, select, new folder, rename, move, copy, and delete with confirmation.

Everything else is an **action**: one shell script. Something done often in the terminal or over SSH can become a button by
adding a script, with no change to Files itself.

| Folder on the Kindle | Holds |
| --- | --- |
| `/mnt/us/inktop/actions/` | The owner's actions. Updates never touch these |
| `/mnt/us/inktop/actions/builtin/` | Actions that come with Inktop |

Files reads both folders each time the menu opens, so a new action shows up without rebuilding or restarting anything.

## On the screen
Set by the planning chat; the owner can change it.
- Opens in `/mnt/us`, which is shown as "Kindle". It cannot go above it. Only [allowed places](#protected-places) can be changed; the others are hidden.
  `inktop/wallpapers` is shown as "Wallpapers", and `inktop/actions` as "Actions", to look at.
- Top: the folder's name and a Back row. Then rows of 100 px: a sign for the kind, the name, and size and date. Folders first, then by
  name. Previous and Next buttons with "Page 2 of 5" instead of scrolling. Bottom bar: Select, New folder, Close.
- A tap opens a folder, a picture (full page, Previous and Next) or a text file (in pages, read only, up to 1 MB). Other files show
  Details.
- A long press of 0.7 s opens the menu of actions, or Select and a tap on several files, then Actions. Moving the finger more than 30 px
  cancels it.
- Copy and Move: choose it, go to the other folder, tap "Paste here". Never overwrite: ask for another name.
- Delete always asks, and names the file or the number of files. It cannot be undone.
- Never follow a link out of `/mnt/us`. When a computer takes the drive, show "The drive is in use by a computer" and touch nothing.
- Stop ends the action and everything it started.

## Protected places
Wanted by the owner on 2026-12-27, so that nothing done in Inktop can break an app or the Kindle. It is to be built, see [fixes](fixes.md#2-protected-places).
- **Can be changed:** `books`, `documents`, `pictures`, Wallpapers, screenshots in the top folder, and folders made with New folder in Files.
- **Everything else is protected,** also folders of apps that Inktop has never seen, and in `documents` the apps' own `.sh` files and Amazon's folders.
- One shared function does every change for Files, Gallery and Browser, and refuses at the moment of the action.
- **Show system files** shows protected places with a lock, to look at only. There is no way to unlock them here. Terminal, Remote and a computer on the cable are not covered.

## Gallery
Asked for by the owner on 2026-12-27; details by the planning chat. Built and tested on a laptop on 2026-12-27, not yet tried on the Kindle. It replaces the Wallpaper app; setting a wallpaper becomes one
of its functions.
- Shows small pictures of the JPEG, PNG and GIF files in `inktop/wallpapers`, `pictures`, screenshots, and folders the owner adds. Not everything on the drive: changed after the owner's
  test, see [fixes](fixes.md). Small pictures are made once and kept in `/tmp`, with a limit on the space.
- **Grouped by date** (owner), newest first, with date headings, in pages. The date is the picture's own when it has one, else the file's.
- **To build: Date or Folder** (asked for by the owner, 2026-12-28). A small switch with two parts, **Date | Folder**, in the title line to the left of "No wallpaper", as high as that button and in the same look. The footer stays as it is. The switch is away while
  pictures are being selected and when there are none.
  - **Date** is the view above, unchanged. It is what a new Kindle starts with. The choice is remembered as `gallery_view` in `settings.conf`.
  - **Folder** has one group for each folder that holds pictures, newest first inside. The heading is the folder's name, in the look of the date headings.
  - Headings: a folder in `pictures` has its own name, such as Drawings; a deeper one is "Folder / Subfolder"; pictures directly in `pictures` are under "Pictures". The other places that the Gallery shows are "Wallpapers", "Screenshots", and the name of each
    folder that the owner added. A heading that is too long is cut at its start.
  - The group with the newest picture comes first (proposed). Empty folders and folders that the Gallery does not show have no group.
  - A picture that is in two folders is shown in both here. In Date it is still shown once. Otherwise a drawing that was set as wallpaper would be missing under Drawings, because the copy in Wallpapers is the one that is shown.
  - Previous, Next and a swipe follow the order of the view from which the picture was opened, on into the next group.
- A tap opens one on the full page. A swipe or Previous and Next show the next one.
- Three pictures in a row, and three rows on every page but the last, in Date and Folder. Their height is calculated from the page, so that three rows and three headings fit above the page buttons: 273 on a page 1347 high. It is the same on all pages.
- **Crop** is offered wherever Rotate is. Its page has the file's name below the title, the picture with the same frame as in [Draw](draw.md), and at the bottom Cancel, Free, Screen, Square and Save copy, which is grey while the frame is the whole picture. It always makes a copy, "<name> cropped", beside the original and with its file time. A JPEG stays a JPEG, all else becomes a PNG. The frame counts after the camera's orientation. Limits as for Rotate: 12.6 million pixels, 40 MB.
- The title is always Gallery. Messages stand on a small line below it and go by themselves.
- The menu of a picture: Set as wallpaper, Rotate (a page with a preview, Turn left, Turn right and Save copy), Crop, Rename, Move or copy, Details (name, size, date, folder), Delete.
- A long press starts selecting several, for Delete or Move.
- Delete always asks first and says how many, or which one. There is no recycle bin, and the question says so.
- It says which picture is the wallpaper. Deleting that one gives the plain page. "No wallpaper" stays possible.
- **Find wallpapers** uses [Wallhaven](https://wallhaven.cc)'s search, without an account or key.
  - Only on a tap: nothing is sent before the owner searches. Only the words typed go out.
  - Always the family-safe setting (`purity=100`), portrait shapes only.
  - Leave out what is over 10 MB or 20 million pixels, by the numbers in the answer, before downloading. Check again while downloading.
  - Small previews first, one page of results at a time, at most one search every 2 seconds, and a clear message when the site says "too many".
  - Saved to `pictures`, with the page's address kept in a small text list next to it, so the maker can be found.
  - Everything from the site is handled by the same process without rights as pages in the [browser](browser.md#safety).
- Downloaded pictures belong to their makers: for personal use, never in the repository.

## Using one
- Long-press a file, a folder or a selection to see the actions that fit it.
- The **Menu** button is for the folder being viewed, with the actions marked `For: folder`.
- `documents`, Wallpapers and Actions cannot be renamed, moved or deleted here.

## Header lines
Each action starts with comment lines, like the library launchers.

| Line | Meaning |
| --- | --- |
| `# Name:` | Text in the menu |
| `# For:` | `image`, `text`, `archive`, `book`, `file`, `folder`, `any`, or endings such as `*.zip` |
| `# Select:` | `one` or `many` |
| `# Ask:` | A question to show first. The typed answer arrives in `INKTOP_ANSWER` |
| `# Confirm: yes` | Ask "Are you sure?" first. Needed for anything that deletes, overwrites or can't be undone |

`Ask` and `Confirm` are optional. An action with a missing or broken header is listed as "can't be used", with the reason.

## Running
- Full paths are passed as separate arguments, never joined into one string, so names with spaces work.
- The working folder is the folder being viewed.
- Exit code 0 means it worked, and the last line of output shows as a short message.
- Any other exit code shows the output on a page that stays until closed.
- A running action shows a Stop button. Files reloads the folder afterwards.

## Safety
Actions run as root. Files only runs scripts from the two actions folders, never one from a download or any other folder.
Only add actions you trust.

## Example

    #!/bin/sh
    # Name: Make a backup copy
    # For: file
    # Select: many
    for file in "$@"; do
        if [ -e "$file.bak" ]; then echo "$file.bak already exists"; exit 1; fi
        cp "$file" "$file.bak" || exit 1
    done
    echo "Copied $# file(s)"

## First built-in actions
These also prove the design: Set as wallpaper, Unzip here, Zip, Save from link, Save picture from this link. Details (size, type, date)
is part of Files itself.

Save from link asks for the link. **Save picture from this link** takes it from a text file sent from the phone or laptop, so nothing has
to be typed. See [ideas](ideas.md#saving-pictures-from-the-browser).

## Adding one later
Tell Claude Code what you keep doing by hand, for example "add a file action that moves all pictures here to Wallpapers".

Repeated tasks that don't involve files belong in **saved commands**, in System, Commands. They are scripts in `/mnt/us/inktop/commands/`
(Inktop's own in `commands/builtin/`) with the same header lines, without `# For:`. One tap runs a command, unless it has `# Confirm: yes`.
