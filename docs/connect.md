# Remote: a terminal from a laptop

SSH is for development only. Daily use is by touch, and the task app syncs its own way without SSH.

Order: Wi-Fi first, then the approval popup, then the cable as a backup. SSH over home Wi-Fi works
on the Kindle. Its messages are still painted text; real windows come next, see [ui.md](ui.md).
The icon is called **Remote**; the scripts keep the names `connect.sh`.

## Version 1: over Wi-Fi

### What the owner does
1. Once: plug the Kindle in as a USB drive and run `laptop/install-remote.sh`. Once per laptop: `laptop/add-laptop.sh`. Eject and
   unplug; Remote does not start while a computer is on the cable.
2. Put the laptop and the Kindle on the same network: home Wi-Fi or a phone hotspot. Tap **Remote**.
3. On the laptop, run the command the Kindle shows, such as `./connect.sh 192.0.2.10`.
4. Open **Remote** again and tap **Turn off**.

### On the Kindle
- Works on any network the Kindle has joined. Without Wi-Fi it says so and stops.
- Tapping Remote opens its page. **Turn on** starts SSH and shows the current address and the exact laptop command. **Turn off**
  stops it and ends every open session. Closing the page leaves it on. A restart leaves it off. Until the windows are built,
  tapping Remote turns it on and off directly.
- Keys only, no passwords. It listens on the Wi-Fi address only. The firewall opens for that interface and port only, and the
  rule is removed when Remote turns off.
- If the address changes, Remote turns off and says so.
- The Kindle stays awake while Remote is on. The previous sleep setting is restored when it turns off, also after a failure.
- It turns off after 30 minutes in a row with nobody connected. The count starts again when the last session ends.
- It never switches the cable's USB mode.
- It stops before changing anything on a model or firmware that has not been tested.
- If a step fails, it says which one, undoes what it started, and never claims something worked without checking.

### On the laptop
- `connect.sh <address>` connects and remembers the address. Without an address it uses the last one.
- The address changes with the network, so the Kindle's host key is stored under one fixed name (`HostKeyAlias` in ssh). A
  different device at that address is then refused.
- On the first connection, the owner compares the key fingerprint on the laptop with the one shown on the Kindle.
- Extra words are run on the Kindle: `./connect.sh <address> free -m`. If the first word is not an address, the last one is used.
- `scp` and `sftp` use a settings file that `connect.sh` writes: `scp -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/`
- With `Include ~/.ssh/inktop_config` at the top of `~/.ssh/config`, plain `ssh inktop-kindle` works too.

### Files
- One settings file for device details, `kindle/inktop/device.conf`: model, firmware, Wi-Fi interface name, port. The port is 2022,
  because KOReader's own SSH server uses 2222.
- The laptops' keys and the Kindle's own key are in `/mnt/us/inktop/keys/`.
- `laptop/install-remote.sh` and `laptop/uninstall-remote.sh`. Uninstall turns Remote off first and asks before removing the laptops' keys.
- Run the script and the SSH server from `/tmp`, not from `/mnt/us`. Remote does not switch USB, but the owner can plug the cable in
  while it is on, and then the laptop uses the same drive. If that happens, turn Remote off and write nothing to `/mnt/us`.

### Tested on the Kindle, over home Wi-Fi
- One tap turns it on, the fingerprints matched, and a root shell opens.
- A key that was not added is refused, and passwords are not offered.
- `scp` and `sftp` copy a file to the Kindle unchanged, and `scp` copies one back.
- Turning it off with two sessions open ended both, restored the sleep setting and left no firewall rule or process. This was
  started from the laptop, not by a tap.

### Still to test on the Kindle
Off by tap, a phone hotspot, a changed address, the cable plugged in while it is on, the 30 minutes, uninstalling, and whether it
really stays awake.

Known limit: a program started over SSH that detaches itself completely can outlive "off". Its connection does not.

### Done when
- The laptop gets a shell over home Wi-Fi and over a phone hotspot.
- Turning Remote off really ends an open session.
- A laptop whose key was not added is refused, and so is a password.
- The normal sleep setting is back after Remote turns off.

## Next: the approval popup
Shows the laptop's name, with **Allow once**, **Always allow**, **Deny**. No answer in 30 seconds means Deny.
- **Allow once**: this one connection. The next one asks again.
- **Always allow**: stored for this laptop's key. It then connects without a popup, only while Remote is on, until it is removed in
  the **Laptops** list. The list, with remove, is built together with this button.
- **Deny**: refused now. The laptop can ask again later.

A new laptop also shows a 6-digit code to match, and is approved on the Kindle before its key is accepted. This replaces
`add-laptop.sh`.

- While Remote is on, a laptop can ask for permission through the popup. While it is off, no laptop can connect or ask.
- Until the popup exists, only laptops added by hand can connect.
- If the popup breaks, kTerm on the Kindle can turn approval off.
- Pairing: a small listener takes the laptop's public key and name. The code must be derived from the key on both sides,
  so a different key shows a different code.
- Per connection: possibly a `command=` entry in `authorized_keys` that waits for the popup, then runs what was asked. `scp` and
  `sftp` must still work through it.

## Other laptops
- They need only our script and an approved key. Inktop and its apps live on the Kindle.
- To change the code there, clone the repository.
- Windows 10 and 11 normally include an SSH client. A Windows script, `connect.ps1`, comes after the Linux one works.
- Office and guest networks often keep devices apart. A phone hotspot usually avoids that, though some phones do the same.

## Later: the cable as a backup
For places without a shared network. The first draft for this is in git, in commit 8523183.
- The cable is either a drive or a network, never both. Turning Remote off brings the drive back.
- USB switch: Amazon's `volumd` property `useUsbForNetwork`, as UsbNetLite does. Its release is for 5.16.3+, so ours must be tested.
- Points 3, 5 and 8 in `build-log.md` must be fixed before its first run. Point 3 can damage files on the drive.
- Usual addresses: Kindle 192.168.15.244, laptop 192.168.15.201.
- On Windows the USB network driver may have to be
  [picked by hand once](https://wiki.mobileread.com/wiki/Kindle_USB_driver_setup), which may need admin rights. Not tested.
