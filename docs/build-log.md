# Build log

Written by Claude Code. Newest first. Say what was tested on the Kindle and what was not.

## For the docs
Corrections for the planning chat to make in the other docs. Remove a line once it is done.

- connect.md and ui.md: the approval popup, the list of allowed laptops and the cable are built, see below. What differs from the docs:
  - The 6-digit code comes from both keys and a random number from each side, not from the laptop's key alone. A code from the key
    alone could be copied: a computer finds another key with the same 6 digits within seconds.
  - That code also covers the Kindle's own key, so nobody compares the long SHA256 code any more. The On screen no longer shows it, and
    the text size for long codes is gone from the style file.
  - "Allow once" really is one connection. `scp` after it asks again. It cannot forward ports.
  - `laptop/add-laptop.sh` is removed: a new laptop just runs `./laptop/connect.sh`. Asking uses `laptop/ask.sh` and port 2023.
  - If the popup breaks: kTerm on the Kindle does not turn approval off, it answers the one laptop that asks, with
    `sh /mnt/us/inktop/connect.sh answer once` (or `always`, `deny`).
  - The Off screen has a row "Connect over", Wi-Fi or USB cable. Both On and Off have a row "Allowed laptops". Rows with an arrow can be
    tapped. A popup takes no taps in its first second.
  - The laptop recognises a Kindle on the cable by the hardware address Amazon's driver gives it, not by USB id.
- connect.md, README.md and device.md: this Kindle's Wi-Fi only has 2.4 GHz (channels 1 to 13), and its Wi-Fi program offers no WPA3.
  So a phone hotspot has to be set to 2.4 GHz and WPA2. A 5 GHz hotspot is not listed at all.
- connect.md and device.md: the Kindle drops Wi-Fi by itself within a second of opening its drive to a computer.
- device.md: the network driver is started by `volumd` with `modprobe g_ether`. The firewall already lets everything in over `usb0`.

## 2026-12-26
- **Approval popup and list of allowed laptops: passed on the Kindle.** Removing the laptop, then Deny, Allow once and Always allow all
  worked, says the owner; the Kindle's log shows the same three answers.
- **30 minutes and staying awake: running.** Remote was turned on over Wi-Fi at about 22:18, with nothing connected.
- **Uninstall and install again: passed on the Kindle.** It removed exactly Remote's 9 files and its log, and kept the list of laptops and the Kindle's key,
  as answered. `check.txt` and `check-remote.txt` from the old checks stay, because this script did not put them there. Remote was gone from the
  library; after installing again it opened and turned on.
- **USB cable network: passed on the Kindle, with one limit.** The laptop got a terminal over the cable, and turning off with the
  cable still in ended it. The drive comes back only after unplugging and plugging in again. The Off page now says so (that text is only
  tested on the laptop). A fake plug-in signal might avoid it; not tried, as it could confuse Amazon's software.
  First try, stopped on the laptop: `connect.sh` added the network for all users of the laptop, and that asked for an
  administrator's password. It now adds it for this user only.
- **Phone hotspot and changed address: passed on the Kindle.** Remote turned off by itself when the network changed. At first the Kindle did not list the
  hotspot; after changing the phone's settings (advice: 2.4 GHz and WPA2) it did. The first try to connect used
  the home Wi-Fi's address and failed; with the address Remote showed it worked. The laptop's message now says to use that one.
- **Cable plugged in while Remote is on over Wi-Fi: Remote turned off by itself, on the Kindle.** The Kindle's system log shows the drive
  opening and Wi-Fi dropping within 1 second, and the sleep setting back at 0 after 5 seconds. Because Wi-Fi goes first, the laptop gets
  no goodbye: the open terminal froze, and ended with "Broken pipe" after unplugging. Remote's page gave the
  cable as the reason. Tried again with the fix below: the terminal ended by itself and said the Kindle can't be reached.
- **A laptop that changes networks: found on the Kindle and fixed.** The laptop's half of the
  fix was seen working in the cable test; the Kindle's half is only tested on the laptop. The terminal froze for about 45
  seconds, then ended with a timeout. Now it ends after about 15 to 20 seconds and says what to check. The Kindle also drops such a laptop
  after about a minute; before, it could count as connected for hours, and the 30 minutes would not start.
  Laptop tests now: 122 of the connection, 54 of the page, list and popup, 8 of the first-window test.
- **The rest of Remote is built: approval popup, list of allowed laptops, and the cable. Tested on the laptop, installed on the Kindle,
  not used there yet.** The owner asked to finish it all first and test it together.
  - `ui/ask.lua` listens for new laptops while Remote is on; `ui/approve.lua` is the popup; `connect.sh` keeps the list. One request at a
    time, 10 seconds of rest after a Deny. Removing a laptop ends its sessions.
  - The cable: `connect.sh on cable` asks Amazon's `volumd` for the network, and gives the drive back as the very last step, after the log
    is saved. It does not start while a computer is connected. **Switching has never been tried on this Kindle.** UsbNetLite's
    source warns that two other models could crash when switching back while unplugged; whether this one can is not known.
  - Laptop tests: 116 checks with real SSH logins, 53 of the page, list and popup, 8 of the first-window test; also with BusyBox's tools.
  - On the Kindle, only this was tried: the listener starts and answers a well-formed request, on 127.0.0.1, and
    denies it when nobody can be asked.
- **Open test 1, off by tap with a session open: passed on the Kindle.** The owner saw all screens as planned and nothing cut off.
  The session ended when Remote turned off, and new connections were refused. The sleep setting was back at 0 afterwards.
  - Changed after it, at the owner's wish: two thin buttons side by side, and "Turn off" only.
- **Remote's page: built, tested on the laptop, and running on the Kindle.** Off, starting, on and problem, on the window base.
  - `connect.sh` no longer paints on the screen or uses timers. It writes what is going on to `/tmp/inktop-remote.state`;
    `ui/remote.lua` shows that file and starts `connect.sh on` or `off`. So closing the page, or a crash of it, leaves Remote on.
  - The page looks once a second and draws only what changed: laptops coming and going, the time it will turn off, and Off with the
    reason when it turns off by itself. If the background part dies, the page turns off what is left and says so.
  - Laptops are counted by login, not by connection: two sessions from one laptop count once, and a login that fails does not
    count. The 30 minutes now also start from the last real login.
  - The SSH server's messages were lost, because it drops them when it goes to the background by itself. It now stays in the
    foreground of its own process, and they are in the log. That log stays on the Kindle, and holds laptops' addresses.
  - Without KOReader the page cannot open: tapping Remote then does nothing visible. The installer checks for it.
  - Laptop tests: 74 checks with real SSH logins, also with BusyBox's text tools; 32 of the page with a stand-in for `connect.sh`;
    8 of the first-window test. The page also ran with the real `connect.sh`: on, a laptop, a crash, off, a changed address.
- Window Test was deleted from the Kindle: the library item, `window-test.lua` and its files in `/tmp`.
- **First-window test on the Kindle, third round: the popup shows over home and over kTerm. The opening time is just missed.**
  - Popup, started from the background: in the middle and 880x480 both times, 0.5 s over home and 0.6 s over kTerm. Close worked both
    times, and the same app was in front afterwards.
  - Touches outside it, over kTerm: 10, and the screen did not change. Over home: not tried, no touch was made there.
  - Opening the page from a tap: 2.2 s, twice. Just over the target of 2 s. The test's own screen watcher was taking about 40% of the
    processor, so this is probably too high. `tests/window-watch.lua` can now watch touches only; to be measured again with that.
  - Memory 1.6 MB not shared with others. The inverted button is in screen memory after 40 to 89 ms.
  - Run again with touches watched only: the page opened 2.1 s after the tap (one run), still just over the target. The launcher takes
    the first 0.6 s, before our script starts.
  - Popup over home again: 14 touches outside it, none reached our window, and home was still the app in front afterwards.
  - The owner saw nothing open behind the popup.
  - Opening again from a tap, touches watched only: 2.1 s with dark mode off and 2.3 s with it on. So 2.1 to 2.3 s in three runs: the
    target of 2 s is **missed**.
  - Dark mode, switched from Amazon's own panel over our open page, on and then off: our window stayed open and Close worked after both.
    No touch in the panel reached our page.
  - The setting reads `Y8INV` when on and `Y8` when off. The event `nightModeStateChanged` came both times, and our window knew the new
    setting about 0.1 s after the display changed. The page also opened with dark mode already on, and knew it.
  - Seen by the owner in dark mode: the picture we correct looked normal. The owner did not describe the plain picture or the text.
  - The owner accepts the opening time for now. The test is finished.
- **Dark mode, read from the Kindle's window manager (tried in the third round above):** `epdcMode` of `com.lab126.winmgr` holds it and reads `Y8` now, with
  dark mode off. Setting it changes the display's grey mode for the whole screen, refreshes everything, and sends the event
  `nightModeStateChanged`. So our windows should be inverted too, and only pictures need correcting. The first-window test checks it.
- **First-window test on the Kindle, second round: parts 1 and 2 pass except the opening time.** Paused there by the owner.
  - One tap on Close closed the page. All 38 touches reached our window, none went through. Home was never seen in between.
  - The library came back exactly as before, 1.5 s after Close and 1.3 s after `kill -9`.
  - Memory, measured from outside: 7.3 MB in use, 1.5 MB of it not shared with others. Target 30 MB: met.
  - Tap: the inverted button is in screen memory after about 50 ms. The delay of the e-ink itself is not measured.
  - Opening took 2.7 s from the touch: missed. The page was drawn twice, and loading the fonts held it up. Changed: it asks for its
    real size before drawing, and loads the fonts while the window manager works. Started from the laptop, three times, it now takes
    0.6 to 0.7 s and draws once. **Not measured from a real tap yet**; the launcher adds 0.5 to 0.7 s.
  - Still to run: opening from a tap, the popup over home and over kTerm, and dark mode.
- **First-window test, first round: part 1 was run twice on the Kindle. It failed; stopped there.** Parts 2 to 6 (kill, popups, dark mode) not run yet.
  - Failed: Close lay past the bottom edge, and only its top line showed. The window manager moves the page 101 px down, below the
    status bar, and shortens it from 1448 to 1347 after it was drawn; our window did not notice. Fixed, and `tests/test-window.py` now
    imitates it: 8 checks pass on the laptop. Tested on the Kindle in the second round.
  - Opening: 1.6 and 1.7 s from the start of our script, but 2.3 s from the touch, because the launcher takes about 0.7 s first. The
    target of 2 s is met only without the launcher. About 1.2 s of it is between creating the window and its first drawing.
  - Tap: a touch reaches us in 2 to 9 ms and the inverted button is in screen memory 27 to 53 ms later. The e-ink itself cannot be
    measured this way.
  - Memory: the window's own count says 2 MB. That is less than on the laptop (10 MB), so it is not trusted until checked another way.
  - Home never came back in between, going by checksums of the screen: library, a blank white screen for about 1.2 s, our window.
  - Touches: all 18 in the first run reached our window. In the second, 14 of 16 did; the other two are
    unexplained; the owner saw no panel open. It did not happen again in the second round. The library came back after Close both times.
- First-window test as first written, before it was run: `kindle/inktop/ui/` holds the start of the window base (`ui.lua`: page, popup,
  text, button), the look (`style.lua`) and the test (`window-test.lua`). The library item is `Window Test`. It runs from a copy in
  `/tmp`, so that `/mnt/us` stays free for the laptop and KOReader's own libraries stay out of the window.
  On the laptop, in a nested screen: the page and popup open, Close inverts and closes, sliding off Close does nothing, about 10 MB.
- **The timed messages were run on the Kindle, and they are not good enough.** Home does come back by itself, but the order is:
  "Done running" from the launcher, home, the address and code, home again. A touch in between still opens things. The owner
  rejected this. Remote needs a real window with buttons, not painted text and timers.
  - The launcher prints the script's output with FBInk unless the script has the line `# DontUseFBInk`.
  - It also stays the app in front until its script ends, so a window should be opened by that script itself.
  - GTK 2, X11 and the awesome window manager are on the Kindle. No compiler for the Kindle is set up on the laptop.
- **Turning Remote off with two sessions open was tested on the Kindle**, started from the laptop, not by a tap: both sessions ended, the
  sleep setting went back to 0, and no firewall rule, process or folder was left.
- After Remote was turned off and tapped on again, the laptop reconnected without asking about the code: the Kindle kept its key.
- Kindle Check and Remote Check were removed from the Kindle at the owner's request. They stay in the repository.
- **Fault found on the Kindle:** "Remote is ON" stayed on a white screen, while touches still reached the home app under it and
  opened things. The text is painted with `eips`, which is not a window. Asking `com.lab126.appmgrd` to start
  `app://com.lab126.booklet.home` changed the picture (checked by comparing the screen memory) with Remote still on.
  Remote now does that itself: after about 45 seconds for the address and code, 13 for other messages, and only while the home app is
  in front. 55 checks passed on the laptop; for the Kindle see above. Until the text goes, touches still pass
  through it. The approval popup needs a real window for this reason.
- **Remote was run on the Kindle for the first time, over home Wi-Fi, and works.** Tested there:
  - One tap turns it on. The fingerprint on the Kindle and on the laptop were the same. A terminal opens as root.
  - A key that was not added is refused. Passwords are not offered; the only way in is a key.
  - `scp`, old-style `scp -O` and `sftp` copy a file to the Kindle unchanged, and `scp` copies one back.
  - It listens on the Wi-Fi address only, with one incoming and one outgoing firewall rule. The keep-awake setting reads 1.
    216 MB of memory is available with it on.
  - Not tested yet: turning it off with a session open, the sleep setting afterwards, a phone hotspot, a changed address, plugging in
    the cable while it is on, the 30 minutes, uninstalling, and whether the Kindle really stays awake.
- The laptop's settings file also answers to `inktop-kindle`. With one `Include` line in `~/.ssh/config`, plain `ssh inktop-kindle` works.
- **Remote over Wi-Fi, version 1, is written.** Run on the Kindle later, see above. No popup and no cable network.
  - `kindle/inktop/connect.sh` replaces the cable draft. It runs from `/tmp`. A background part, the monitor, turns Remote off when:
    it is tapped again, the address changes, Wi-Fi is lost, a computer takes the cable, the server stops, or nobody has been
    connected for 30 minutes in a row. It then ends all sessions, closes the firewall and restores the sleep setting, and names
    anything it could not undo.
  - The Kindle makes its own key before the first connection and shows its fingerprint, worked out with `openssl`.
  - `kindle/inktop/device.conf` holds the model, firmware, Wi-Fi interface and port. Anything else is refused.
  - `laptop/`: `connect.sh` and `add-laptop.sh` rewritten, `install-remote.sh` and `uninstall-remote.sh` new.
  - Review points 1, 2, 3 (without the USB switch), 4, 5, 6, 7 and 9 below are dealt with. Point 8 is only about the cable.
  - Tests: 50 checks passed at first on the laptop, with real logins to KOReader's version of dropbear, built by `tests/build-dropbear.sh`
    (2026.95; the Kindle has 2026.92). They pass again with BusyBox text tools. The Kindle's own commands are stand-ins.
  - Not confirmed yet: that setting `preventScreenSaver` keeps it awake.
  - A program started over SSH that detaches itself completely can outlive "off". Its connection does not.
- **Remote Check was run on the Kindle, first version. The USB part failed; the rest worked.** It showed:
  - `wlan0` is the Wi-Fi interface and `ifconfig` gives its address. `cmState` of `com.lab126.wifid` reads CONNECTED.
  - `preventScreenSaver` can be read and set; it reads 0. Setting it was not tried.
  - `/tmp` is a link to `/var/tmp`, in memory, 56 MB free. KOReader's dropbear 2026.92 starts from there.
  - `openssl`, `sha256sum` and `base64` are there and give the right result. There is no `ssh-keygen` or `dropbearkey`.
  - The firewall drops incoming connections unless a rule allows them. Port 2022 is free.
  - USB without a cable: the controller's state is "not attached", and `driveModeState` of `com.lab126.volumd` is 0.
  - The library drew over the message asking for the cable, and a change in free space made the script stop early. Both were fixed.
- **Remote Check, fixed version, was run on the Kindle and finished, with the cable in the laptop.** While the laptop has the drive:
  - the controller's state is "configured", `driveModeState` is 1, `userstoreIsAvailable` is 0, and `/mnt/base-us` is gone.
  - `/mnt/us` stays in the list of mounts, so it says nothing. Remote used it as one of three signs; it now uses `/mnt/base-us`.
  - After ejecting, with the cable still in, the drive is back but the controller still says "configured". Remote treats that as
    connected, so the owner has to unplug first. Unplugged, all of it returns to normal.
- After that, Remote's lasting messages are drawn again after 5 seconds, because the library would have covered the address and code
  too. It also asks `driveModeState`. 53 checks pass on the laptop.
- **Kindle Check was run on the Kindle** by tapping it in the library, and it finished. Only reading was tested. It showed:
  - Firmware 5.15.1.1, kernel 4.1.15-lab126, armv7l. Library launchers run as root.
  - Board `amzn,imx6sll-rex`, visible screen 1072x1448, 8-bit grey, rotation value 3. This fits a Paperwhite 4. The Kindle does not
    give its sales name; the match comes from board plus screen size, because other models can share the board.
  - Memory: 490 MB, 218 MB available with Amazon's interface running. `/mnt/us`: 6.2 GB, 6.1 GB free.
  - `g_ether` and `g_mass_storage` are both there as modules. `g_mass_storage` was loaded.
  - `useUsbForNetwork` exists and reads 0. Setting it to 1 has not been tried.
  - KOReader's `dropbear`, terminal devices, and all six commands Remote needs are there.
  - Registered app names: Settings `com.lab126.booklet.settings`, browser `com.lab126.browser`, Amazon's home `com.lab126.booklet.home`
    and `com.lab126.KPPMainApp`, picture viewer `com.lab126.booklet.imageviewer`. Registered only; opening them was not tried.
  - Only the renamed updaters, `otaupd.bck` and `otav3.bck`, are in `/usr/bin`. `lab126_gui` is running.
  - Plain `date` prints a garbled time zone. The clock should ask for the parts it needs, such as `date +%H:%M`.
- Kindle Check reviewed. Every command only reads; the one file it writes is `/mnt/us/inktop/check.txt`. Added: which user it runs
  as, model name, visible screen size, terminal devices, and whether the tools Remote needs exist. Dry run on the laptop: a missing
  command is noted in the file and the rest continues. Then run on the Kindle, see above.
- Remote draft reviewed, not changed and not run on the Kindle. The 14 laptop checks still pass, but they use stand-ins. Compared with
  the current public source of KOReader's SSH server and UsbNetLite. To fix in step 1, before its first run:
  1. No model or firmware check: it only looks for `g_ether`, so it would change USB on an untested Kindle.
  2. Turning off stops the SSH listener but not sessions already open. Their processes stay behind.
  3. After switching back to the drive, the script, and any open session, may still be using `/mnt/us`, and it still writes
     `connect.log` there. The laptop may own the drive by then. Run from `/tmp` and finish writing before the switch.
  4. The idle timer looks once every 30 minutes, so it can switch off seconds after someone disconnects. The "30 to 60 minutes
     with nobody connected" written below is wrong: it is 0 to 30 minutes after the last disconnect.
  5. Failure messages say the cable is a normal drive again even when the switch back did not work.
  6. "Details are in connect.log" is wrong: without `-E` the SSH server writes to the system log.
  7. `-r host_key` does nothing useful. The server makes its keys in `ssh/settings/SSH/dropbear_*_host_key`, which the
     `host_key*` line in `.gitignore` does not match.
  8. `laptop/connect.sh` also accepts USB id 0525:a4a2, which any Linux gadget can use, not only a Kindle.
  9. No uninstall script yet. The IP address and USB details are not in a device settings file.
  Only the Kindle can answer: does the cable switch work on 5.15.1.1, and does `usb0` keep its address when the cable is plugged in later?
- Renamed to Inktop everywhere, including the folder on the Kindle (`/mnt/us/inktop`). Checks run again and pass.
- Connect, first version: `kindle/inktop/connect.sh`, a **Remote** library item (first named Connect), `laptop/connect.sh` and `laptop/add-laptop.sh`
  (Linux with NetworkManager only). Tap to turn on, tap to turn off. Off by itself after 30 to 60 minutes with nobody connected.
  Keys only, on the cable's address only. If a step fails it switches back to the USB drive. A restart also does.
- `tests/test-connect.sh`: 14 checks pass on the laptop, using stand-ins for the Kindle's commands. Not run on the Kindle.
  `laptop/connect.sh` has only been syntax-checked, since it needs the real Kindle.
- `Kindle Check` written. Syntax checked on the laptop. Not run on the Kindle.
