"""Every page at phone size, light and dark: nothing sticks out, everything has a name, no errors, no other site."""
import re
import unittest

from common import BrowserCase, add_cases
from look import LOOK
from sample import sample_backup

PAGES = ["", "notes", "notes/archive", "exercise", "calendar", "calendar/2027-05", "calendar/2026-12-04",
         "event/new/2026-12-31", "event/edit/e2", "types", "types/new", "types/edit/market", "settings", "look", "week-start", "widgets", "backup", "dashboard", "leetcode"]
LARGE_TEXT = """() => document.addEventListener("DOMContentLoaded", () => {
  const sheet = new CSSStyleSheet();
  sheet.replaceSync(":root { font-size: 150% }");
  document.adoptedStyleSheets = [sheet];
})"""

# The height that a finger reaches, with the room around it that is not painted. Of what the design draws close together, only the kind is named.
CLOSE = ".dy, .eg button, .cp, .seg label, .sg label, .ks *, .paper *, .tight .rw"
REACH = """(close) => [...document.querySelectorAll("a, button, label:has(input), input.fld")].filter((e) => e.getClientRects().length && !e.disabled && !e.matches(close) && !(e.matches("input, .fld") && e.closest(".fld")) ).map((e) => {
  const more = getComputedStyle(e, "::after");
  const room = more.content === "none" || more.position !== "absolute" ? 0 : Math.max(0, -parseFloat(more.top)) + Math.max(0, -parseFloat(more.bottom));
  return [e.getAttribute("aria-label") ?? e.innerText, e.offsetHeight + room];
}).filter(([, height]) => height < 43)"""
WIDTHS = """() => { const w = (s) => document.querySelector(s)?.getBoundingClientRect().width; return [w("#app"), w(".sy2")]; }"""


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

    def test_reach(self):
        """what is small to the eye reaches 44 px for the finger, where nothing else is in the way"""
        context, page = self.fresh()
        self.restore(page, self.backup)
        for route in PAGES:
            page.go(route)
            self.equal(page.run(REACH, CLOSE), [], route)
        context.close()

    def test_one_column(self):
        """in a wide window there is one column of 430 px, with the bars"""
        context, page = self.fresh(width=1100)
        self.equal(page.run(WIDTHS), [430, 430])
        page.go("calendar")
        self.equal(page.run("""() => document.querySelector(".tb").getBoundingClientRect().width"""), 430)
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


add_cases(Pages, [(f"every page at {w}, {'dark' if d else 'light'}", (w, d)) for w in (360, 412, 1100) for d in (False, True)], every_page)

if __name__ == "__main__":
    unittest.main()
