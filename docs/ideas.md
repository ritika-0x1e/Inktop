# Ideas

## Asked for by the owner
- Daily task app, with a phone version. See [below](#task-app).
- [Dashboard](dashboard.md): a lock-screen wallpaper with widgets from the Kindle, KOReader and the task app.
- Simple games made by the owner.
- Light browser to look things up and save pictures, without copying links. See [below](#saving-pictures-from-the-browser).
- From the earlier notes : calendar with small markers, notes, expense tracker, weather, LeetCode widgets.
- System page: battery, storage, memory and running programs. In the first version of the [home](home.md).

## Suggested
- Calculator. Weather is now part of the [home](home.md#weather).
- Linux tools: a small Alpine Linux kept in one file on the Kindle's drive and opened from the Terminal, for installing tools
  such as Git and Python. Not decided. See [research](research.md#small-linux-distributions).
- Send files or a link from the phone or laptop.
- Saved links and commands to tap, and copy and paste in our own apps.
- Sketch: now asked for by the owner, see [Draw](draw.md).

## Task app
Asked for by the owner:
- Tasks, expenses, simple notes, calendar events and marks, LeetCode and similar.
- It gives this data to the lock-screen [dashboard](dashboard.md), which is a separate part of Inktop. The app does the Drive sync.
- A phone version for the heavy typing, kept in sync with the Kindle.
- Simple text files in a shared Drive folder, not a heavy database.

Proposed, not decided:
- The Kindle keeps its own copy, so it works offline, and syncs when on Wi-Fi.
- Small files, such as one per day.
- If both sides changed the same file, keep both versions.
- Replaced by [pairing with the phone](daily.md#signing-in), the Kindle does not sign in to Google itself: Sign-in uses Google's flow for
  [devices with limited input](https://developers.google.com/identity/protocols/oauth2/limited-input-device). The Kindle shows
  a short code, and the owner enters it on the phone and approves. No password is typed on the Kindle.
- For Drive, that flow allows only the `drive.file` and `drive.appdata` scopes. `drive.file` covers only files the app itself
  made, so the Kindle can't see the rest of the Drive, and the phone app must use the same Google Cloud project.
- The saved sign-in token and any client secret stay on the Kindle, never in git. Other people using Inktop need their own
  Google project.

Not tested: Drive sync and this sign-in on the Kindle.

## Saving pictures from the browser
The aim is no copying and pasting of links.
- **Save pictures** button, outside Amazon's browser because we can't add buttons inside it. It reads the address of the open
  page, lists the pictures on it, and saves the ones tapped. Not tested: whether the address can be read.
- If it can't, send the link from the phone or laptop instead.
- When choosing another browser, saving a picture by long-press is a wish.
