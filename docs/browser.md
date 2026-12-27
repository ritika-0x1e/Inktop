# Browser

Our own light browser for looking things up and saving pictures. Step 4 of the [plan](plan.md). Its tile is
**Browser**. Built and tested on a laptop on 2026-12-27, not yet tried on the Kindle.
The design is a proposal of the planning chat, 2026-12-26; the owner can change it. Amazon's browser stays for heavy sites.

## First version: a reading browser
- Shows a page as text, links and pictures. No JavaScript, no videos, no logins, no cookies kept. Many sites need JavaScript and will look
  poor or empty: then say so, with a button "Open in Amazon's browser".
- Start page: a search box (DuckDuckGo's `lite` page) and saved links. Then Back, Address, Save link, Close.
- Pages instead of scrolling, with Previous and Next. Links are underlined and at least 60 px high to tap.
- **Saving a picture:** long-press it, then "Save" or "Save and set as wallpaper". It goes to `/mnt/us/inktop/wallpapers/` or
  `/mnt/us/pictures/`. No link is copied or typed.
- Saved links are one text file on the Kindle, never in git.

## Version 2, from the owner's test on 2026-12-27
Built and tested on a laptop on 2026-12-27, not yet tried on the Kindle.
- One tile, **Browser**, opens this light browser. The tile belongs to the home: where our browser is not installed, it opens Amazon's.
- A button **Open in Amazon's browser** is always there and passes the current address on. A page that is empty without scripts explains that in
  one sentence and offers the same button.
- No JavaScript here: a browser that runs it is too heavy for this project. For wallpapers there is a search in the
  [Gallery](files.md#gallery) that does not need it.

## Safety
The pages come from strangers, and Inktop runs as root.
- Only `http` and `https`, certificates always checked, no address on the Kindle itself or in the local network, also after a redirect.
- Limits: 2 MB for a page, 10 MB for a picture, 20 s, 5 redirects. Pictures only as JPEG, PNG or GIF, and at most 20 million pixels.
- Fetching, reading the page and opening pictures run in their own process, which first gives up root's rights. If the Kindle does not
  allow that, the page is not opened. If the process fails, the browser shows a problem and goes on.
- File names are made by us, never taken from the page. Nothing from a page is ever run or passed to a shell.

## To find out on the Kindle
- Can a process give up root's rights? If not, no page opens, and wallpapers cannot be prepared either.
- Does its `curl` make secure connections to today's sites? Which picture kinds can its GTK open?
- Memory with a long page full of pictures.

## Done when
A search, opening a result, and saving a picture that then is the wallpaper work without typing an address.
