# Device

## Seen on the Kindle
- Firmware 5.15.1.1 (392498 005), jailbroken with WinterBreak2.
- Root shell in kTerm. KOReader, ZenOS 4.4.2, kTerm and KPM are installed.
- Paperwhite 4 (10th generation), judged by its board `amzn,imx6sll-rex` plus screen size. The Kindle does not give its sales name.
- Kernel 4.1.15-lab126, 32-bit ARM (armv7l).
- Visible screen 1072x1448, 8-bit grey. `fb0/virtual_size` is `1088,6144`: 1088 is the width in memory, not on screen.
- 490 MB memory, about 220 MB available with Amazon's interface running. 6.2 GB for files.
- The cable can be a drive (`g_mass_storage`) or a network (`g_ether`); both drivers are there. The switch, `useUsbForNetwork`,
  reads 0 (drive).
- KOReader's SSH server (`dropbear`) and the commands Remote needs are there. Library launchers run as root.
- Registered app names: Settings `com.lab126.booklet.settings`, browser `com.lab126.browser`, Amazon's home
  `com.lab126.booklet.home`. Opening Settings and the browser works.
- Plain `date` prints a garbled time zone, so ask only for the parts needed, such as `date +%H:%M`.
- Amazon's updaters are renamed to `/usr/bin/otaupd.bck` and `/usr/bin/otav3.bck`.
- USB id 1949:0324.
- Wi-Fi interface `wlan0`; `ifconfig` gives its address. The firewall drops incoming connections unless a rule allows them.
- `/tmp` is a link to `/var/tmp`, kept in memory, with 56 MB free. Programs run from there.
- `openssl`, `sha256sum` and `base64` are there. `ssh-keygen` and `dropbearkey` are not.
- While a laptop has the drive, `driveModeState` of `com.lab126.volumd` is 1 and `/mnt/base-us` is gone. `/mnt/us` stays listed.
- GTK 2.20, X11 and the awesome window manager are there. KOReader's LuaJIT shows GTK windows and
  popups that keep the status bar and take touches. Results are in [ui.md](ui.md).
- The library launcher prints "Done running" and a script's output itself, unless the script has the line `# DontUseFBInk`. It stays
  in front until the script ends.
- Dark mode: the display turns round everything in the screen memory, text and pictures alike. In addition, cairo's copy from a pixmap of about 62 px square or more arrives with its greys turned round (204 becomes 51),
  while `gdk_draw_drawable` copies unchanged. Measured off screen on 2026-12-28, dark mode on; not measured in light mode. An earlier note here, that pictures are not inverted, was wrong. The setting is `epdcMode` of `com.lab126.winmgr`, readable and writable: `Y8` off, `Y8INV` on. Event: `nightModeStateChanged`.
  - The window manager does the whole switch when it is written: it changes the screen, saves the choice, redraws and sends the event. Amazon's home app contains
    the same names and listens to the same event, so its quick panel should agree. Read from the files on 2026-12-27; writing it ourselves is not tried yet.
  - Amazon's quick panel opened from the top bar over our test window, which kept the status bar. Our home uses the same kind of window; the owner switched dark mode from it on 2026-12-27 with
    our home open, and it worked.
- Touches, from the Kindle's own log on 2026-12-27: button 1 is the finger. After 0.5 s of holding, button 9 goes down and up at once. Swipes come as buttons 3, 4 and 5. A second finger seems to be
  button 2. The press of a quick tap often arrives only 0.1 to 15 ms before its release.
- Screenshots: `/usr/sbin/screenshot -f <file>` saves the whole screen as a grey PNG in 1.6 s, tested once. Without `-f` it saves `/mnt/us/screenshot_<date>.png`. The touch of two opposite corners did
  not start it.
- `eips` paints on the screen but is not a window: touches reach the app underneath.
- Asking `com.lab126.appmgrd` to start `app://com.lab126.booklet.home` brings Amazon's home back.
- `volumd` starts the cable's network driver with `modprobe g_ether`. The firewall already lets everything in over `usb0`.
- Wi-Fi: 2.4 GHz only (channels 1 to 13), no WPA3. It drops within a second when the drive opens to a computer.

## Apps coming and going (measured in the takeover test)
- `com.lab126.appmgrd` sends `appActivating <0 or 1> "<app>"`: 0 when an app opens, 1 when it is there. Amazon's home is
  `com.lab126.KPPMainApp`. Asking `activeApp` can give the old app for up to a second.
- To bring our window to the front, hide and show it (0.15 to 0.35 s). `gtk_window_present` does nothing.
- A tap in the library first puts `tech.hackerdude.shell_integration.launcher` in front, then Amazon's home again.
- With our page open, 139 to 192 MB of memory were available.
- Closing the browser or Settings opens Amazon's home. Closing kTerm or Remote opened from our page shows our page, without an event.
- KOReader: start it with `--asap`. After it closes, its script needs 3 to 9 s before it opens Amazon's home.
- Come back once, when Amazon's home has finished opening. Leave the window manager alone while KOReader has it paused.
- Commands that opened the apps are in `tests/takeover/apps.txt`.
- Browser with an address: `app://com.lab126.browser?view=<address>`, with `=` and `&` encoded. Without one it opens the last page.

## Verso, a second reader (0.6.8, copied on 2026-12-27)
A separate project, on trial next to KOReader. It is not part of Inktop. Its program answers with its version on this Kindle; **the reader itself has not
been opened yet**. Firmware 5.15.1.1 is not on its list of supported ones, but its start script does not refuse it.
- Files, about 38 MB: `verso/`, `extensions/verso/`, `documents/Verso.sh`. No start at power-on.
- While it runs it pauses the window manager and `volumd`, turns off Amazon's status bar and screensaver, and stops some of Amazon's background
  services, the store among them. When it ends, also after a crash, it starts them again and opens Amazon's home. If its start script itself is killed, a restart
  of the Kindle brings everything back.
- Leave it with **Exit** in the top bar of its home. It has no command to open a given book. It does not start while KOReader runs.
- It switches Wi-Fi by itself (Settings, Wi-Fi & transfer, Automatic Wi-Fi), so Remote may drop while reading.
- It looks for updates of itself. To stop that: Settings, Updates & downloads, Check automatically.
- From Inktop, start `/mnt/us/verso/verso.sh` directly. Its library item waits for a launcher name that is different on this Kindle.
- Uninstall: close it, then delete `verso/`, `extensions/verso/`, `documents/Verso.sh` and `documents/Verso.sh.sdr`. Copy
  `verso/data/` first to keep reading progress and notes.
- Copying it in one piece over Wi-Fi broke off once. In pieces of 2 MB, each checked, it worked.

## Open questions
- Does `usb0` keep its address when the cable is plugged in later?
- Can Amazon's browser save pictures? Manuals list only book and text files.
- How much memory is left with the real home open?

## From other projects, not tried here
- Window title `L:A_N:application_PC:T_ID:<id>` keeps the status bar. kTerm uses `PC:N`, which hides it.
- The Paperwhite 4 uses `g_mass_storage` for the drive and `g_ether` for the network.
- In Inkwell, `src/linux/boot.sh` (start, fallback, USB) and `src/ui/eink.h` (screen, touch) are the parts to learn from.

## Building
Target `kindlepw2` with koxtoolchain and kindle-sdk: https://kindlemodding.org/kindle-dev/kindle-sdk
