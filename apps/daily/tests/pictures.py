"""Pictures of every page at phone size, light and dark:  python3 pictures.py FOLDER
With "icons" instead of a folder it draws the app's icons again."""

import shutil
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import chrome
from common import DAILY, app_functions, site
from sample import sample_backup

PAGES = {
    "home": "", "notes": "notes", "notes-archive": "notes/archive", "note-edit": "notes/edit/n1", "exercise": "exercise", "calendar": "calendar",
    "calendar-day": "calendar/2026-12-04", "event-add": "event/new/2026-12-31", "event-edit": "event/edit/e2", "event-types": "types", "type-edit": "types/edit/market",
    "settings": "settings", "dashboard": "dashboard", "leetcode": "leetcode", "expenses": "expenses",
}

# Ticking cloth with a sheet on it, and three lines of notes.
ICON = """(size, sheet) => {
  let stripes = "";
  for (let x = 32; x < 512; x += 64) stripes += `<rect x="${x - 4}" width="8" height="512"/><rect x="${x - 18}" width="3" height="512"/><rect x="${x + 15}" width="3" height="512"/>`;
  const s = sheet / 320;
  const rows = [-80, 0, 80].map((y) => `<circle cx="${256 - 92 * s}" cy="${256 + y * s}" r="${17 * s}"/><rect x="${256 - 50 * s}" y="${256 + y * s - 9 * s}" width="${158 * s}" height="${18 * s}" rx="${9 * s}"/>`).join("");
  document.body.style.margin = 0;
  document.body.innerHTML = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" fill="#e6e6e6"/><g fill="#bdbdbd">${stripes}</g>` +
    `<rect x="${256 - sheet / 2}" y="${256 - sheet / 2}" width="${sheet}" height="${sheet}" rx="${40 * s}" fill="#fff" stroke="#000" stroke-width="${14 * s}"/>${rows}</svg>`;
  document.body.firstChild.style.display = "block";
}"""


def icons(target):
    browser = chrome.Browser()
    try:
        context = browser.context()
        for name, size, sheet in [("icon-192", 192, 360), ("icon-512", 512, 360), ("icon-maskable-512", 512, 270)]:
            page = context.page()
            page.call("Emulation.setDeviceMetricsOverride", {"width": size, "height": size, "deviceScaleFactor": 1, "mobile": False})
            page.run(ICON, size, sheet)
            (target / (name + ".png")).write_bytes(page.picture())
    finally:
        browser.close()


def pictures(folder, server, temp, width, dark):
    look = "dark" if dark else "light"
    browser = chrome.Browser()
    try:
        backup = temp / f"backup-{width}-{look}.txt"
        backup.write_text(sample_backup(app_functions(browser, server)), "utf-8")
        page = browser.context().page(server.url, width=width, dark=dark)

        def shot(name, full=True):
            page.shot(folder / f"{name}-{width}-{look}.png", full)

        shot("home-empty")
        page.go("notes")
        shot("notes-empty")
        page.go("settings")
        page.file("#restore-file", backup)
        page.see("In the file")
        shot("restore", False)
        page.tap("Restore")
        page.see("Restored.")
        page.run("""() => document.querySelector("#messages").replaceChildren()""")
        for name, route in PAGES.items():
            page.go(route)
            page.run("() => document.activeElement?.blur()")
            shot(name)
        page.go("notes")
        page.tap("Change: Return the ladder")
        shot("notes-bar", False)
        page.go("dashboard")
        page.tap(".area[data-widget=calendar]")
        shot("dashboard-chosen")
        page.drag(".area[data-widget=notes]", 0, -160, hold=0.4, look=lambda: shot("dashboard-moving", False))
        page.go("types/edit/holiday")
        page.tap("Delete type")
        shot("type-in-use", False)
        page.go("settings")
        for name in ["LeetCode", "Expenses"]:
            page.tap(name)
        page.go("")
        shot("home-all-widgets")
        for name in ["about", "privacy", "terms"]:
            page.open(f"{server.url}{name}.html")
            shot(name)
        if page.errors:
            raise RuntimeError("\n".join(page.errors))
    finally:
        browser.close()


def main(args):
    if len(args) != 1:
        sys.exit("Which folder?")
    if args[0] == "icons":
        return icons(DAILY / "phone/icons")
    folder = Path(args[0])
    folder.mkdir(parents=True, exist_ok=True)
    temp = Path(tempfile.mkdtemp(prefix="daily-pictures-"))
    files = site.make_site()[1]
    server = site.Server(lambda: files).start()
    try:
        with ThreadPoolExecutor(4) as pool:
            for done in [pool.submit(pictures, folder, server, temp, width, dark) for width in (360, 412) for dark in (False, True)]:
                done.result()
    finally:
        server.stop()
        shutil.rmtree(temp, ignore_errors=True)


if __name__ == "__main__":
    main(sys.argv[1:])
