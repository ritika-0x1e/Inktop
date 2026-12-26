# Build log

Written by Claude Code. Newest first. Say what was tested on the Kindle and what was not.

## For the docs
Corrections for the planning chat to make in the other docs. Remove a line once it is done.

- README and plan: Connect over the cable is now written too, not only Kindle Check. Not run on a Kindle.
- connect.md: the first version goes straight to the cable. SSH over Wi-Fi was not built, because it has no yes yet.
- connect.md: until the approve popup exists, a laptop is added with `laptop/add-laptop.sh` while the Kindle is a USB drive.

## 2026-12-26
- Renamed to Inktop everywhere, including the folder on the Kindle (`/mnt/us/inktop`). Checks run again and pass.
- Connect, first version: `kindle/inktop/connect.sh`, a **Connect** library item, `laptop/connect.sh` and `laptop/add-laptop.sh`
  (Linux with NetworkManager only). Tap to turn on, tap to turn off. Off by itself after 30 to 60 minutes with nobody connected.
  Keys only, on the cable's address only. If a step fails it switches back to the USB drive. A restart also does.
- `tests/test-connect.sh`: 14 checks pass on the laptop, using stand-ins for the Kindle's commands. Not run on the Kindle.
  `laptop/connect.sh` has only been syntax-checked, since it needs the real Kindle.
- `Kindle Check` written. Syntax checked on the laptop. Not run on the Kindle.
