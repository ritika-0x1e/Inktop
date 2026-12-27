"""The editor of the Kindle's dashboard."""
import unittest

from common import BrowserCase
from sample import sample_backup, sample_entries

START = "exercise 3, reading 9, calendar 12, notes 12"
# The widgets from top to bottom, with their width in columns.
WIDGETS = r"""[...document.querySelectorAll(".area")].map((a) => a.dataset.widget + " " + a.getAttribute("aria-label").match(/, (\d+) of/)[1]).join(", ")"""
GUIDES = """() => getComputedStyle(document.querySelector(".guides")).display"""
INSIDE = """() => {
  const panel = document.querySelector(".panel.notes").getBoundingClientRect();
  const items = [...document.querySelectorAll(".panel.notes li")];
  return { n: items.length, fits: items.at(-1).getBoundingClientRect().bottom <= panel.bottom, cut: Boolean(document.querySelector(".cut")) };
}"""


class Dashboard(BrowserCase):
    def open(self, entries=None):
        context, page = self.fresh()
        file = self.temp / "b.txt"
        file.write_text(sample_backup(self.app, entries), "utf-8")
        self.restore(page, file)
        page.go("dashboard")
        return context, page

    def widgets(self, page):
        return page.run(f"() => {WIDGETS}")

    def wait(self, page, wanted):
        page.until(f"(w) => {WIDGETS} === w", wanted)

    def test_preview(self):
        """the preview has the Kindle's shape, the phone's data and no hidden types"""
        context, page = self.open()
        self.equal(self.widgets(page), START)
        shape = page.run("""() => { const b = document.querySelector(".kindle").getBoundingClientRect(); return b.width / b.height; }""")
        self.assertLess(abs(shape - 1072 / 1448), 0.001)
        self.equal(page.run("""() => document.querySelectorAll(".kindle .day .symbol").length"""), 6, "the star of the hidden type is left out")
        self.assertNotIn("Dentist", page.run("""() => document.querySelector(".kindle").textContent"""), "no names of events")
        self.equal(page.run("""() => document.querySelector(".stage + *") && [...document.querySelectorAll("button")].find((b) => b.innerText === "Send to Kindle").disabled"""), True)
        page.see("Connect a Kindle first")
        context.close()

    def test_move(self):
        """hold to move, a short touch only scrolls, and the draft stays"""
        context, page = self.open()
        page.drag(".area[data-widget=notes]", 0, -160)
        self.equal(self.widgets(page), START, "without holding nothing moves")
        page.run("() => scrollTo(0, 0)")
        page.tap(".area[data-widget=calendar]")
        looked = []

        def look():
            self.assertNotEqual(page.run(GUIDES), "none", "guides only while moving")
            self.equal(page.run("""() => document.querySelectorAll(".area.chosen").length"""), 1, "only the moved one has a frame")
            looked.append(True)

        page.drag(".area[data-widget=notes]", 0, -160, hold=0.45, look=look)
        self.equal(looked, [True])
        self.wait(page, "exercise 3, reading 9, notes 12, calendar 12")
        self.equal(page.run(GUIDES), "none")
        page.call("Page.reload")
        page.ready()
        self.wait(page, "exercise 3, reading 9, notes 12, calendar 12")
        page.tap("Reset")
        page.tap("Reset")
        self.wait(page, START)
        self.equal(page.errors, [])
        context.close()

    def test_resize(self):
        """resize by the corner, turn off and bring back"""
        context, page = self.open()
        page.tap(".area[data-widget=calendar]")
        page.drag(".corner", -110, 0)
        self.wait(page, "exercise 3, reading 9, calendar 8, notes 12")
        page.tap(".area[data-widget=exercise]")
        page.tap("Turn off Exercise")
        self.wait(page, "reading 12, calendar 8, notes 12")
        page.tap("+ Exercise")
        self.wait(page, "exercise 3, reading 9, calendar 8, notes 12")
        page.tap("Weather off")
        page.until("""() => !document.querySelector(".k-weather")""")
        page.tap("+ Weather")
        page.until("""() => Boolean(document.querySelector(".k-weather"))""")
        page.tap("Show dark")
        self.equal(page.run("""() => document.querySelector(".stage").classList.contains("dark") && document.documentElement.className"""), "light")
        self.equal(page.errors, [])
        context.close()

    def test_keyboard(self):
        """the same with a keyboard"""
        context, page = self.open()
        focus = lambda w: page.run("(n) => document.querySelector(`.area[data-widget=${n}]`).focus()", w)
        focus("notes")
        page.key("ArrowUp")
        self.wait(page, "exercise 3, reading 9, notes 12, calendar 12")
        self.equal(page.run("() => document.activeElement.dataset.widget"), "notes")
        focus("calendar")
        page.key("ArrowLeft", True)
        self.wait(page, "exercise 3, reading 9, notes 12, calendar 8")
        focus("exercise")
        page.key("Delete")
        self.wait(page, "reading 12, notes 12, calendar 8")
        context.close()

    def test_settings(self):
        """widgets switched on in Settings take their place, those off are not there"""
        context, page = self.open()
        page.go("settings")
        page.tap("LeetCode")
        page.tap("Expenses")
        page.go("dashboard")
        self.equal(self.widgets(page), "leetcode 3, exercise 3, reading 6, calendar 8, expenses 4, notes 12")
        context.close()

    def test_damaged(self):
        """a damaged draft gives the start layout and says so"""
        bad = {"items": [{"widget": "games", "x": 0, "y": 0, "w": 3, "h": 3}], "off": [], "weather": True}
        context, page = self.open([*sample_entries(self.app), {"kind": "layout", "id": "draft", "time": 5, "content": bad}])
        page.see("The saved draft was damaged")
        self.equal(self.widgets(page), START)
        context.close()

    def test_notes_fit(self):
        """as many notes as fit, and one that is too long ends in dots"""
        note = lambda id, text, order: {"kind": "note", "id": id, "time": 5, "content": {"text": text, "done": False, "archived": False, "order": order}}
        context, page = self.open([note(f"n{i}", f"Note number {i}", i) for i in range(40)])
        a = page.run(INSIDE)
        self.assertTrue(3 < a["n"] < 12 and a["fits"] and not a["cut"], a)
        context.close()
        context, page = self.open([note("n", "A very long note about nothing. " * 80, 1), note("m", "Next", 2)])
        self.equal(page.run(INSIDE), {"n": 1, "fits": True, "cut": True})
        context.close()


if __name__ == "__main__":
    unittest.main()
