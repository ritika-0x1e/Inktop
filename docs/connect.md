# Remote: a terminal from a laptop

SSH is for development only. Daily use is by touch, and the task app syncs its own way without SSH.

Finished on 2026-12-26 and tested on the Kindle. Wi-Fi first, the cable as a backup. The pages are described in [ui.md](ui.md).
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
- **If the Wi-Fi is lost, Remote waits up to 3 minutes** and goes on when the same network comes back: the same name and the same address. Its page says "Remote is waiting", for which network and until when. Nobody gets in meanwhile, and not before the network is known to be the same. An open terminal can end in a longer gap; connect again then.
  Another network, or no return in 3 minutes: it turns off. Locking, Turn off, the cable, the 30 minutes and the time limit end it while it waits too. A network whose name was never known is not waited for.
- The Kindle does not fall asleep by itself while Remote is on: about once a minute its idle timer is started anew. The power button locks it as always, and locking turns Remote off with "The Kindle was locked." See the [hotfix](fixes.md#hotfix-the-power-button-does-not-lock-while-remote-is-on).
  Only if the timer cannot be written does Remote use `preventScreenSaver`, which blocks the button, and its page says so. However Remote ends, `preventScreenSaver` is 0 afterwards.
- It turns off after 30 minutes in a row with nobody connected. The count starts at the last real login or when the last session ends.
- **To build:** on for 2 hours at most, see [the time limit](#to-build-the-time-limit).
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

- The popup: Deny, Allow once, Always allow, and removing a laptop.
- A phone hotspot, a changed address, the 30 minutes, uninstalling and installing again. Staying awake: marked as passed by the owner.
- The cable plugged in while Remote is on over Wi-Fi: it turns off by itself.
- The network over the cable: a terminal opens, and turning off ends it.

### Good to know
- This Kindle's Wi-Fi has only 2.4 GHz and no WPA3. Set a phone hotspot to 2.4 GHz and WPA2, or the Kindle does not list it.
- The Kindle drops Wi-Fi within a second of opening its drive to a computer.
- After using the network over the cable, the drive comes back only after unplugging and plugging in again.
- Not tried on the Kindle: a short login starting the 30 minutes again.

Known limit: a program started over SSH that detaches itself completely can outlive "off". Its connection does not.

### Done when
- The laptop gets a shell over home Wi-Fi and over a phone hotspot.
- Turning Remote off really ends an open session.
- A laptop that was not allowed is refused, and so is a password.
- The normal sleep setting is back after Remote turns off.


## To build: the time limit
**Built and tested on the laptop on 2026-12-27, not yet on the Kindle.** `/proc/uptime` on the owner's Kindle does count sleep, read the same day.

Asked for by the owner on 2026-12-27: Remote is on for 2 hours at most, then it has to be turned on by hand again. Details by the planning chat.

**Today**, read in the code: there is no such limit. The 30 minutes count only while nobody is connected, so one open session keeps Remote on for as long as it lasts. It
also ends when the Wi-Fi is lost for more than 3 minutes or comes back as another network, a computer takes the drive, or the SSH server stops. A restart leaves it off. If the monitor itself dies, nothing closes the
SSH server or the firewall: that must change too.

- **The end is fixed when Remote is turned on.** Logins, open sessions, "Always allow" or tapping Turn on while it is on do not move it. Off and on again starts new 2 hours.
- **It ends like Turn off:** server, open sessions, firewall and the sleep setting. The page says "Remote was on for 2 hours and turned off".
- **Sleep counts.** Use the time since the Kindle started, `/proc/uptime`, not the clock, so a changed clock makes no difference. On this kernel it should include sleep; check
  that on the Kindle. After waking past the end, no new login may succeed: check the end again where a login is accepted, not only in the monitor's loop.
- **If the monitor dies, Remote closes.** A second small watcher ends everything when the monitor is gone or the end has passed, and the monitor does the same if the watcher
  is gone.
- **The page** shows the time of this limit, "Turns off at 14:35". The switch-off after 30 minutes with nobody connected stays, on top of it.
- **One value** in the settings file, in minutes. Missing, wrong or over 120 means 120.
- **Two old faults in the same place** (`take_lock`): two quick taps can both take over a lock that was left behind, and with a full `/tmp` it tries for ever. Take over a
  left lock in one step, and give up after a few tries with a clear message.
- **Tests**, with a short limit: idle, an open session, during a copy, after a changed clock, monitor killed, watcher killed, on while on, off and on again, a wrong value,
  full `/tmp`. Only the Kindle can show: sleep past the end, and the real 2 hours.
- **When it is built:** run Remote's tests while working and `tests/run-all.sh` once at the end, and write it in `build-log.md`. Do not copy it to the Kindle: it is checked first and
  then installed together with version 2.

## The approval popup
Shows the laptop's name and a 6-digit code, with **Allow once**, **Always allow**, **Deny**. No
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
Works on this Kindle. For places without a shared network. On Remote's page, set "Connect over" to USB cable, and on
the laptop run `./laptop/connect.sh cable`. For now that needs Linux with NetworkManager.
- The cable is either a drive or a network, never both. Turning Remote off brings the drive back.
- USB switch: Amazon's `volumd` property `useUsbForNetwork`, as UsbNetLite does. Its release is for 5.16.3+, but it works here on 5.15.1.1.
- Never switch while a computer has the drive open: eject and unplug first. Remote does not start while a computer is connected.
- Giving the drive back is the very last step, after the log is saved. Nothing uses `/mnt/us` after it.
- UsbNetLite's source warns that two other models could crash when switching back while unplugged. Turning off with the cable in
  worked here; unplugged was not tried, so turn off with the cable still in.
- The laptop recognises the Kindle by the hardware address Amazon's driver gives it, not by USB id.
- Usual addresses: Kindle 192.168.15.244, laptop 192.168.15.201.
- On Windows the USB network driver may have to be
  [picked by hand once](https://wiki.mobileread.com/wiki/Kindle_USB_driver_setup), which may need admin rights. Not tested.
