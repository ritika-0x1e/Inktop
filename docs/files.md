# Files

A file manager for touch that can grow. **Nothing here is built yet.** This is the design for step 3 of the [plan](plan.md).

## Small core, everything else is an action
The core is fixed: browse, open, select, new folder, rename, move, copy, and delete with confirmation.

Everything else is an **action**: one shell script. Something done often in the terminal or over SSH can become a button by
adding a script, with no change to Files itself.

| Folder on the Kindle | Holds |
| --- | --- |
| `/mnt/us/inktop/actions/` | The owner's actions. Updates never touch these |
| `/mnt/us/inktop/actions/builtin/` | Actions that come with Inktop |

Files reads both folders each time the menu opens, so a new action shows up without rebuilding or restarting anything.

## Using one
- Long-press a file, a folder or a selection to see the actions that fit it.
- The current folder has its own menu, for actions marked `For: folder`.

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
These also prove the design: Set as wallpaper, Unzip here, Zip, Details (size, type, date), Save from link.

Save from link takes a link sent from the phone or laptop. It is the fallback for the planned **Save pictures** button, which
aims to need no links at all. See [ideas](ideas.md#saving-pictures-from-the-browser).

## Adding one later
Tell Claude Code what you keep doing by hand, for example "add a file action that moves all pictures here to Wallpapers".

Repeated tasks that don't involve files belong in **saved commands**. They use the same header format, so one script style
covers both.
