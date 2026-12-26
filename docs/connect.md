# Connect: a terminal from any laptop, by cable

## What the owner does
1. Plug in the cable and tap **Connect** on the Kindle.
2. Run one script on the laptop (Linux/Mac: `connect.sh`, Windows: `connect.ps1`).
3. First time only: check the code matches and approve.

## The popup
Shows the laptop's name, with **Deny**, **Allow once**, **Allow for 1 hour**. No answer in 30 seconds means Deny.
A new laptop also shows a 6-digit code to match, and is approved on the Kindle before its key is accepted.
A **Laptops** list can remove one later.

**Open question for the owner:** "Allow for 1 hour", or "Always" for laptops they trust?

## Rules
- Keys only, no shared password. The finished version listens only while Connect is on, and only on the cable.
- If the popup breaks, kTerm on the Kindle can turn approval off.
- Turning Connect off brings back the normal USB drive.

## How it could work
- USB switch: Amazon's `volumd` property `useUsbForNetwork`, as UsbNetLite does. Its release is for 5.16.3+, so ours must be tested.
- SSH server: the `dropbear` that came with KOReader.
- Pairing: a small listener takes the laptop's public key and name. The code must be derived from the key on both sides,
  so a different key shows a different code.
- Approval per connection: possibly a `command=` entry in `authorized_keys` that waits for the popup, then runs what was
  asked. File copying (scp, sftp) must still work through it.
- Usual addresses: Kindle 192.168.15.244, laptop 192.168.15.201.

## Build order
1. KOReader's own SSH server (port 2222) over home Wi-Fi, with this laptop's key and no password login.
   Proposed: The owner has not yet said yes to Wi-Fi. For building only, and off when not in use.
2. Our own cable switch, on and off.
3. SSH over the cable. 4. Laptop scripts and guide. 5. Approval popup. 6. Laptops list.
