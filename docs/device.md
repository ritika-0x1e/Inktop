# Device

## Seen on the Kindle
- Firmware 5.15.1.1 (392498 005), jailbroken with WinterBreak2.
- Root shell in kTerm. KOReader, ZenOS 4.4.2, kTerm and KPM are installed.
- 490 MB memory, about 222 MB available with Amazon's interface running. 6.2 GB for files.
- `fb0/virtual_size` is `1088,6144`.
- Amazon's updaters are renamed to `/usr/bin/otaupd.bck` and `/usr/bin/otav3.bck`.
- USB id 1949:0324.

## Likely, to confirm with Kindle Check
- Paperwhite 4 (10th generation), 1072x1448.
- `g_ether` exists, so the cable can become a network.

## Open questions
- Does `lipc-set-prop com.lab126.volumd useUsbForNetwork 1` work on this firmware?
- How does our home come back after an app closes or Home is pressed? No documented method found.
- What is the app name of Amazon's Settings?
- Can Amazon's browser save pictures? Manuals list only book and text files.
- How much memory is left with our home open?

## Useful commands (from published projects, not run here yet)
- Open the browser: `lipc-set-prop com.lab126.appmgrd start app://com.lab126.browser`
- Keep the status bar: put `PC:T` in the window title, for example `L:A_N:application_PC:T_ID:org.inktop.home`

## From other projects, not tried here
- Window title `L:A_N:application_PC:T_ID:<id>` keeps the status bar. kTerm uses `PC:N`, which hides it.
- `lipc-wait-event` on `com.lab126.appmgrd` may report `appActivating`. Folio uses this on newer firmware.
- KOReader hides Amazon's bar and opens `com.lab126.booklet.home` on exit. Our home must handle that.
- The Paperwhite 4 uses `g_mass_storage` for the drive and `g_ether` for the network.
- In Inkwell, `src/linux/boot.sh` (start, fallback, USB) and `src/ui/eink.h` (screen, touch) are the parts to learn from.

## Building
Target `kindlepw2` with koxtoolchain and kindle-sdk: https://kindlemodding.org/kindle-dev/kindle-sdk
