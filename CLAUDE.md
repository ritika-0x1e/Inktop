# Inktop: instructions for Claude Code

You are the builder. Ideas and docs are kept from the owner's planning chat; the owner decides.

## Before you build
1. Read `docs/plan.md` for the current step, then the doc for that step.
2. Check `docs/decisions.md`. Do not reopen a decision; ask the owner if one blocks you.
3. Build only the current step.

## Who writes what
- You: code, tests, and `docs/build-log.md` (what was built, what was tested on the Kindle, what failed).
- Planning chat: every other file in `docs/`. If one is wrong, list it under "For the docs" in `docs/build-log.md`.

## Git
The owner commits and pushes by hand. Only read from git (`status`, `diff`, `log`, `show`).
Never commit, push, stage, change branches or history, or add a co-author line. When work is ready, list the changed files
and suggest a commit message.

## The device
Facts and open questions are in `docs/device.md`. In short: firmware 5.15.1.1, ARM, soft-float target `kindlepw2`,
about 220 MB of memory available, slow greyscale e-ink screen, BusyBox shell. `/mnt/us` on the Kindle is the USB drive.

## Never
- Delete, patch or replace Amazon's home app (`/app/KPPMainApp`). A mistake can leave a blank screen.
- Rename or run `/usr/bin/otaupd.bck` or `/usr/bin/otav3.bck`. Their names are what blocks updates. Never update the firmware.
- Start anything at power-on before the plan reaches that step.
- Write outside `/mnt/us`, or restart the Kindle, without asking the owner first. For system files, also write down how to undo it.
- Run `stop lab126_gui` from kTerm on its own. kTerm runs inside that interface and closes with it.
- Use a shared or default SSH password, or allow password login at all. SSH over Wi-Fi is approved (2026-12-26): keys only, off by default, only while Remote is on.
- Use `sudo` without asking.
- Put private keys, passwords or Wi-Fi details in git.
- Touch `koreader/`, `kmc/`, `libkh/` or `system/` on the Kindle's drive unless the step needs it.

## Always
- Say plainly what was tested on the Kindle and what was not. Passing on the laptop is not tested on the Kindle.
- Make things tappable. The owner should not have to type commands on the Kindle's keyboard.
- Keep a way back: a restart (hold power about 40 seconds) must return the normal Kindle.
- Put the Kindle's own files under `/mnt/us/inktop/`, and library launchers in `/mnt/us/documents/`.
- Shell scripts for the Kindle use `#!/bin/sh`, no bash features. Check them with `sh -n`.
- Learn from Inkwell how things work, but the look is the owner's own. Credit any reused code and keep its licence.

## This is meant for other people too
- Assume the repository is public. No names, emails, home paths, serial numbers, IP addresses of real networks, or photos.
- Read screen size, touch device and model from the Kindle. Never hard-code one Kindle's values outside a device profile.
- On a model or firmware nobody has tested, say so on screen and stop before changing anything.
- Every install step has an uninstall step. Settings belong in one file that survives updates.
- `README.md` lists only models that were tested on real hardware.
- Anything specific to one Kindle model (screen size, kernel modules, input devices) lives in one device settings file.
- Each installable part has its own install and uninstall script.
- No Amazon files, fonts, firmware or copied artwork in the repository.
- Record the source and licence of anything reused in `docs/credits.md`. Never copy GPL or noncommercial code into our own files.

## Local notes
If `CLAUDE.local.md` exists, read it too. It holds notes for one builder's laptop and is never committed.

## Library launchers
A `.sh` file in `/mnt/us/documents/` shows up in the Kindle's library and runs when tapped. It starts with:

    #!/bin/sh
    # Name: Kindle Check
    # Author: inktop
