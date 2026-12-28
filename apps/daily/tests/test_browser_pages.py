"""Every page at phone size, light and dark: nothing sticks out, everything can be tapped and read, no errors, no other site."""
import re
import unittest

from common import BrowserCase, add_cases
from look import LOOK
from sample import sample_backup

PAGES = ["", "notes", "notes/archive", "exercise", "calendar", "calendar/2027-05", "calendar/2026-12-04",
         "event/new/2026-12-31", "event/edit/e2", "types", "types/new", "types/edit/market", "settings", "dashboard", "leetcode", "expenses"]
LARGE_TEXT = """() => document.addEventListener("DOMContentLoaded", () => {
  const sheet = new CSSStyleSheet();
  sheet.replaceSync(":root { font-size: calc(150% + (var(--wide) - 384px) / 24) }");
  document.adoptedStyleSheets = [sheet];
})"""


class Pages(BrowserCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.backup = cls.temp / "b.txt"
        cls.backup.write_text(sample_backup(cls.app), "utf-8")

    def test_large_text(self):
        """with a much larger text size in the phone nothing sticks out"""
        context, page = self.fresh(before=[LARGE_TEXT])
        self.restore(page, self.backup)
        for route in PAGES:
            page.go(route)
            self.equal(page.run(LOOK), [], route)
        page.go("notes")
        page.tap(".paper textarea")
        page.tap("Change: Water")
        self.equal(page.run(LOOK), [], "note bar")
        context.close()


def every_page(self, case):
    width, dark = case
    context, page = self.fresh(width=width, dark=dark)
    for route in ["", "notes", "calendar", "settings", "dashboard"]:
        page.go(route)
        self.equal(page.run(LOOK), [], f"empty {route}")
    self.restore(page, self.backup)
    for route in PAGES:
        page.go(route)
        self.equal(page.run("() => document.documentElement.className"), "dark" if dark else "light")
        self.equal(page.run(LOOK), [], route)
    page.go("notes")
    page.tap(".paper textarea")
    page.tap("Change: Water")
    self.equal(page.run(LOOK), [], "note bar")
    self.equal(page.errors, [])
    self.equal([r for r in page.requests if not r.startswith(self.url) and not re.match("(blob|data):", r)], [])
    context.close()


add_cases(Pages, [(f"every page at {w}, {'dark' if d else 'light'}", (w, d)) for w in (360, 412) for d in (False, True)], every_page)

if __name__ == "__main__":
    unittest.main()
