# Remote: a terminal from a laptop

SSH is for development only. Daily use is by touch, and the task app syncs its own way without SSH.

Wi-Fi first, the cable as a backup. SSH over home Wi-Fi works on the Kindle. The approval popup, the list of allowed laptops and the
cable are built and installed, but tested only on the laptop. The pages are described in [ui.md](ui.md).
The icon is called **Remote**; the scripts keep the names `connect.sh`.

## Over Wi-Fi

### What the owner does
1. Once: plug the Kindle in as a USB drive and run `laptop/install-remote.sh`. Eject and unplug; Remote does not start while a computer is on the cable.
2. Put the laptop and the Kindle on the same network: home Wi-Fi or a phone hotspot. Open **Remote** and tap **Turn on**.
3. On the laptop, run the command the Kindle shows, such as `./laptop/connect.sh 192.0.2.10`, in the Inktop folder.
   The first time, both show a 6-digit code: tap Allow only if they are the same. A new laptop needs nothing else.
4. Open **Remote** again and tap **Turn off**.

### On the Kindle
- Works on any network the Kindle has joined. Without Wi-Fi it says so and stops.
- Tapping Remote opens its page. **Turn on** starts SSH and shows the current address and the exact laptop command. **Turn off**
  stops it and ends every open session. Closing the page leaves it on. A restart leaves it off.
- Keys only, no passwords. It listens only on the address of the connection in use. Over Wi-Fi the firewall opens for that
  interface and Remote's ports only, and the rules are removed when Remote turns off.
- If the address changes, Remote turns off and says so.
- The Kindle stays awake while Remote is on. The previous sleep setting is restored when it turns off, also after a failure.
- It turns off after 30 minutes in a row with nobody connected. The count starts at the last real login or when the last session ends.
- Over Wi-Fi it never switches the cable's USB mode.
- It stops before changing anything on a model or firmware that has not been tested.
- If a step fails, it says which one, undoes what it started, and never claims something worked without checking.

### On the laptop
- `connect.sh <address>` connects and remembers the address. Without an address it uses the last one.
- The address changes with the network, so the Kindle's host key is stored under one fixed name (`HostKeyAlias` in ssh). A
  different device at that address is then refused.
- The 6-digit code also covers the Kindle's own key, so nobody compares the long fingerprint any more.
- Extra words are run on the Kindle: `./connect.sh <address> free -m`. If the first word is not an address, the last one is used.
- `scp` and `sftp` use a settings file that `connect.sh` writes: `scp -F ~/.ssh/inktop_config picture.png inktop:/mnt/us/`
- With `Include ~/.ssh/inktop_config` at the top of `~/.ssh/config`, plain `ssh inktop-kindle` works too.

### Files
- One settings file for device details, `kindle/inktop/device.conf`: model, firmware, Wi-Fi interface name, ports. SSH uses 2022,
  because KOReader's own SSH server uses 2222. New laptops ask on 2023.
- The laptops' keys and the Kindle's own key are in `/mnt/us/inktop/keys/`.
- `laptop/install-remote.sh` and `laptop/uninstall-remote.sh`. Uninstall turns Remote off first and asks before removing the laptops' keys.
- Run the script and the SSH server from `/tmp`, not from `/mnt/us`. Over Wi-Fi the owner can still plug the cable in
  while it is on, and then the laptop uses the same drive. If that happens, turn Remote off and write nothing to `/mnt/us`.

### Tested on the Kindle, over home Wi-Fi
- One tap turns it on, the fingerprints matched, and a root shell opens.
- A key that was not added is refused, and passwords are not offered.
- `scp` and `sftp` copy a file to the Kindle unchanged, and `scp` copies one back.
- Turning it off with two sessions open, started from the laptop, ended both, restored the sleep setting and left no firewall rule or
  process.
- Turning it off by a tap with a session open ended it, refused new connections and restored the sleep setting.

Most of this was before the popup and the cable were added, so a login has to be tried again with the installed version.

### Still to test on the Kindle
- The popup: a new laptop with matching codes, Allow once, Always allow, Deny, no answer, and removing a laptop from the list.
- A phone hotspot, a changed address, the cable plugged in while Remote is on over Wi-Fi, and the 30 minutes.
- Whether it really stays awake, and uninstalling.
- The [cable](#the-cable-as-a-backup), last.

Known limit: a program started over SSH that detaches itself completely can outlive "off". Its connection does not.

### Done when
- The laptop gets a shell over home Wi-Fi and over a phone hotspot.
- Turning Remote off really ends an open session.
- A laptop that was not allowed is refused, and so is a password.
- The normal sleep setting is back after Remote turns off.

## The approval popup
Built, not used on the Kindle yet. Shows the laptop's name and a 6-digit code, with **Allow once**, **Always allow**, **Deny**. No
answer in 30 seconds means Deny.
- **Allow once**: this one connection. The next one asks again, also `scp`. It cannot forward ports.
- **Always allow**: stored for this laptop's key. It then connects without a popup, only while Remote is on, until it is removed under
  **Allowed laptops** on Remote's page. Removing a laptop ends its sessions.
- **Deny**: refused now. The laptop can ask again after 10 seconds.

How it works:
- A new laptop runs `./laptop/connect.sh` like any other. That uses `laptop/ask.sh` to ask on port 2023, where the Kindle listens while
  Remote is on. One request at a time. While Remote is off, no laptop can connect or ask.
- The code comes from both keys and a random number from each side. From the laptop's key alone it could be copied: a computer finds
  another key with the same 6 digits within seconds.
- If the popup breaks, kTerm on the Kindle can answer the one laptop that is asking: `sh /mnt/us/inktop/connect.sh answer once`, or
  `always`, or `deny`. Approval cannot be turned off.

## Other laptops
- They need only our script and an approved key. Inktop and its apps live on the Kindle.
- To change the code there, clone the repository.
- Windows 10 and 11 normally include an SSH client. A Windows script, `connect.ps1`, comes after the Linux one works.
- Office and guest networks often keep devices apart. A phone hotspot usually avoids that, though some phones do the same.

## The cable as a backup
Built, **never switched on this Kindle**. For places without a shared network. On Remote's page, set "Connect over" to USB cable, and on
the laptop run `./laptop/connect.sh cable`. For now that needs Linux with NetworkManager.
- The cable is either a drive or a network, never both. Turning Remote off brings the drive back.
- USB switch: Amazon's `volumd` property `useUsbForNetwork`, as UsbNetLite does. Its release is for 5.16.3+, so ours must be tested.
- Never switch while a computer has the drive open: eject and unplug first. Remote does not start while a computer is connected.
- Giving the drive back is the very last step, after the log is saved. Nothing uses `/mnt/us` after it.
- UsbNetLite's source warns that two other models could crash when switching back while unplugged. Whether this one can is not known.
- The laptop recognises the Kindle by the hardware address Amazon's driver gives it, not by USB id.
- First test: over Wi-Fi everything works and the owner's files are copied off the Kindle. Turn off with the cable still in.
- Usual addresses: Kindle 192.168.15.244, laptop 192.168.15.201.
- On Windows the USB network driver may have to be
  [picked by hand once](https://wiki.mobileread.com/wiki/Kindle_USB_driver_setup), which may need admin rights. Not tested.
