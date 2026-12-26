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
  `com.lab126.booklet.home`. Opening Settings and the browser is not tested yet.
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
- Dark mode inverts the whole display. It is `epdcMode` of `com.lab126.winmgr`: `Y8` off, `Y8INV` on. Event: `nightModeStateChanged`.
- `eips` paints on the screen but is not a window: touches reach the app underneath.
- Asking `com.lab126.appmgrd` to start `app://com.lab126.booklet.home` brings Amazon's home back.
- `volumd` starts the cable's network driver with `modprobe g_ether`. The firewall already lets everything in over `usb0`.

## Open questions
- Does setting `useUsbForNetwork` to 1 really turn the cable into a network on this firmware?
- Does `usb0` keep its address when the cable is plugged in later?
- How does our home come back after an app closes or Home is pressed? No documented method found.
- Can Amazon's browser save pictures? Manuals list only book and text files.
- How much memory is left with our home open?

## Useful commands (from published projects, not run here yet)
- Open the browser: `lipc-set-prop com.lab126.appmgrd start app://com.lab126.browser`
- Keep the status bar: put `PC:T` in the window title, for example `L:A_N:application_PC:T_ID:org.inktop.home`

## From other projects, not tried here
- Window title `L:A_N:application_PC:T_ID:<id>` keeps the status bar. kTerm uses `PC:N`, which hides it.
- `lipc-wait-event` on `com.lab126.appmgrd` may report `appActivating`. Folio uses this on newer firmware.
- KOReader's start script pauses the window manager (`awesome`) while it runs, and opens `com.lab126.booklet.home` on exit. Our home
  must handle both.
- The Paperwhite 4 uses `g_mass_storage` for the drive and `g_ether` for the network.
- In Inkwell, `src/linux/boot.sh` (start, fallback, USB) and `src/ui/eink.h` (screen, touch) are the parts to learn from.

## Building
Target `kindlepw2` with koxtoolchain and kindle-sdk: https://kindlemodding.org/kindle-dev/kindle-sdk
