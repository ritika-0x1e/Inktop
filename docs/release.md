# Releases, install and updates
This is **version 4**, after Daily: the first release, with KOReader required. **Version 5** is the second release, where KOReader becomes optional.
**Decided by the owner on 2026-12-27:** no copying by hand for updates. When a new release exists, an update icon appears on the home. A tap shows what is new, a tap on
Update installs it, and Inktop loads itself again. Everything else here is the proposed design around that. Nothing is built yet.

## First install, by a command
Wanted by the owner: the way KOReader was installed, with no copying to the drive. On the owner's Kindle, KOReader and kTerm came from KPM, the Kindle Package Manager that is
there after the jailbreak, out of the KindleModding package list. Commands for it are typed in the Kindle's search bar.

1. **Main way:** `;kpm install inktop`. For this, KindleModding has to accept Inktop in its list.
2. **If they do not:** our own KPM list, for example on GitHub Pages. It has to be added on the Kindle once, by a longer command in kTerm.
3. **Fallback:** the zip from GitHub Releases, copied over the cable.

Every way uses the same install script:
- It checks the model and firmware, and on an untested one it says so and stops before changing anything.
- KOReader is required (decision of 2026-12-26). KOReader and kTerm are in the same list. If KOReader is missing, the script installs it or names the command.
- Verso is not in our package. Whether Inktop offers it at all depends on the owner's trial of it, which is not finished.
- **Uninstall** removes everything of ours, and asks before removing settings, keys and wallpapers.

The phone app is not in the Kindle package. Its code is in this repository, and whoever wants it deploys their own copy, with their own Worker and Google project.

## Choosing the parts
Wanted by the owner on 2026-12-27: whoever installs picks the reader and the parts they want, so nothing unused takes up room. Details proposed.
- The command installs what is always there: Home, Files, System, Settings, Remote and Terminal. Remote stays off until it is turned on. Terminal is kTerm for now.
- When Inktop opens for the first time, a setup page offers the rest, each with a tick and its size: Browser, Gallery, saved commands, Daily, and the
  reader. A page, because a command in the search bar cannot ask questions.
- Reader, version 4: KOReader is required and always there. Another reader can be chosen beside it: Amazon's own, or Verso if the owner keeps it after the trial.
- Reader, version 5: KOReader is one choice among the others. The list of readers can grow later, so a reader is one small file, like an app.
- Only the chosen parts are downloaded, and each is checked like an update before it is used.
- A part that is not chosen is not on the Kindle, has no tile and runs nothing. What a part needs is chosen with it, and the page says why.
- **System, Parts** adds or removes parts later. Removing deletes the part's files and keeps its notes and settings, unless the owner asks to delete those too.
- An update touches only the parts that are there.
- Version 5 needs Inktop's own copies of the tools it now borrows from KOReader. Only then can KOReader be left out.

## Looking for a new release
- About once a day, and only while Wi-Fi is already on. It never turns Wi-Fi on.
- One request to GitHub's releases, with nothing in it about the owner or the Kindle.
- On by default, with a switch in System.
- A failed check is silent. System, About shows it, with the time of the last check.

## What the owner sees
- A small icon in the home's top area, only when a newer release exists for this model and firmware. No popup, and never over a book.
- A tap opens a page with the version, size, notes, **Update** and **Later**.
- While updating, one page shows the step: downloading, checking, installing.
- Inktop closes and opens again in the new version. The Kindle does not restart. A release can say that it needs a restart; the page then asks first.
- **Go back** in System returns to the version before.

## Installing an update
1. Refuse, with the reason, while Remote is on, a computer has the drive, or another of our pages has unsaved text.
2. Check the battery and the free space, then download into a new folder under `/mnt/us/inktop`.
3. Check the signature made with the owner's release key, before anything is unpacked. The public key is in the installed version. The private key is never in the
   repository or on GitHub.
4. Check the checksum of every file.
5. Put the new version beside the old one, then switch by one small step. Power lost at any moment must leave one whole version.
6. Load Inktop again, and nothing else. If the new home does not report itself open within a set time, the old version comes back by itself and says so.

Always:
- Settings, wallpapers, saved pages, commands and Remote's keys are not touched.
- The version before is kept.
- An older version is never accepted, except when the owner chooses Go back.
- Only Inktop is updated: never Amazon's firmware, KOReader, Verso or kTerm.

## Before the first public release
- Several days on the owner's Kindle without trouble.
- KOReader is required. Our own copies of its tools, with their licences in [credits.md](credits.md), come in version 5.
- The owner thinks about a licence, perhaps MIT, once version 5 is tested. Until then `README.md` says plainly that none is chosen. Without one, others have no clear right
  to change or share the code. If KindleModding's list asks for a licence, the owner decides then.
- `README.md` names only the tested model and firmware.
- Verso and kTerm are linked, not bundled.
- Install by the command, and uninstall, tested on the Kindle.

## To test
- KPM. From its [guide](https://kindlemodding.org/kindle-dev/kpm/creating-a-package.html) and the files on the Kindle, read on 2026-12-27:
  - A package is a `.kpkg` made with `kpm-helper.py`, with a `manifest.json` and optional `install.sh`, `uninstall.sh` and `launch.sh`, run by `sh`. They may not write to the system.
  - The manifests on the Kindle have a list of dependencies, empty in both. The guide does not describe it, so whether we can name KOReader there is to be tried.
  - The guide says nothing about signatures or checksums. Until we know, count a KPM install as not checked.
  - The guide says nothing about notices for new versions, so the update icon is ours to build.
  - How to get into the KindleModding list: their page has no steps yet, so ask them.
- KPM and our update button must not fight over the same files. KPM upgrades by running `uninstall.sh upgrade`, then the new `install.sh`; our uninstall must keep
  the settings then. KPM's own record of the version is also wrong after an update by our button.
- Which signature tool the Kindle has, or which small one can be shipped.
- How to switch versions safely on the Kindle's FAT drive, also when power is lost in the middle.
- Whether our download code can follow GitHub's release address, which leads to another address.
- Loading everything again without a restart. Today a restart is needed after copying a new version, because the old one runs from memory.

## Done when
A test release appears on the Kindle and installs with one tap on Update, and Inktop opens in the new version with all settings kept. A damaged download, a wrong signature,
an older version, a full drive, a new home that does not open and a power cut in the middle each leave a working Inktop.
