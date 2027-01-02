"""The editor of the Kindle's dashboard."""
import unittest

from common import BrowserCase
from sample import sample_backup, sample_entries

START = "leetcode 3, exercise 3, reading 6, calendar 8, expenses 4, notes 12"
# The widgets from top to bottom, with their width in columns.
WIDGETS = r"""[...document.querySelectorAll(".w:not(.wx)")].map((a) => [a, a.getBoundingClientRect()]).sort(([, a], [, b]) => a.top - b.top || a.left - b.left).map(([a]) => a.dataset.widget + " " + a.getAttribute("aria-label").match(/, (\d+) of/)[1]).join(", ")"""
# Without LeetCode and Expenses the calendar has the whole width, so there is room to change it.
FEWER = "exercise 3, reading 9, calendar 12, notes 12"
GUIDES = """() => getComputedStyle(document.querySelector(".guide")).display"""
CHOSEN = """() => [document.querySelectorAll(".sel").length, document.querySelector(".sel")?.dataset.widget, document.querySelector(".tight .rw b").textContent]"""
INSIDE = """() => {
  const box = document.querySelector("[data-widget=notes] > div");
  const items = [...box.querySelectorAll("li")].filter((li) => !li.hidden);
  return { n: items.length, fits: box.scrollHeight <= box.clientHeight };
}"""


class Dashboard(BrowserCase):
    def open(self, entries=None):
        context, page = self.fresh()
        file = self.temp / "b.txt"
        file.write_text(sample_backup(self.app, entries), "utf-8")
        self.restore(page, file)
        page.go("dashboard")
        return context, page

    def fewer(self):
        off = [{"kind": "widget", "id": w, "time": 5, "content": {"use": False}} for w in ("leetcode", "expenses")]
        context, page = self.open([*sample_entries(self.app), *off])
        self.equal(self.widgets(page), FEWER)
        return context, page

    def widgets(self, page):
        return page.run(f"() => {WIDGETS}")

    def wait(self, page, wanted):
        page.until(f"(w) => {WIDGETS} === w", wanted)

    def test_preview(self):
        """the preview has the Kindle's shape and the phone's data; a box is always chosen; nothing invented"""
        context, page = self.open()
        self.equal(self.widgets(page), START)
        self.equal(page.run(CHOSEN), [1, "leetcode", "LeetCode"], "the first box is chosen at the start")
        self.assertNotIn("Dentist", page.run("""() => document.querySelector(".ks").textContent"""), "no names of events")
        page.see("Not synced yet")
        page.tap("Send")
        page.see("Sending comes when a Kindle can be paired.")
        page.tap("[data-widget=notes]")
        self.equal(page.run(CHOSEN), [1, "notes", "Notes"])
        page.tap("Dark preview")
        self.equal(page.run("""() => document.querySelector(".ks").classList.contains("dark") && document.documentElement.className"""), "light")
        self.equal(page.run(CHOSEN), [1, "notes", "Notes"], "drawing the page again keeps the chosen box")
        page.tap("Back")
        page.go("dashboard")
        self.equal(page.run(CHOSEN), [1, "leetcode", "LeetCode"], "a new visit starts again")
        page.see("Dark preview")
        context.close()

    def test_move(self):
        """hold to move, a short touch only scrolls, and the draft stays"""
        context, page = self.open()
        page.drag("[data-widget=notes]", 0, -120)
        self.equal(self.widgets(page), START, "without holding nothing moves")
        page.run("() => scrollTo(0, 0)")
        page.drag("[data-widget=calendar]", 0, 0, hold=0.45)
        self.equal(page.run(CHOSEN), [1, "calendar", "Calendar"], "held without moving, it is chosen")
        looked = []

        def look():
            self.assertNotEqual(page.run(GUIDES), "none", "guides only while moving")
            self.equal(page.run("""() => document.querySelectorAll(".sel").length"""), 1, "only the moved one has a frame")
            looked.append(True)

        page.drag("[data-widget=notes]", 0, -130, hold=0.45, look=look)
        self.equal(looked, [True])
        moved = "leetcode 3, exercise 3, reading 6, notes 12, calendar 8, expenses 4"
        self.wait(page, moved)
        self.equal(page.run(GUIDES), "none")
        self.equal(page.run(CHOSEN), [1, "notes", "Notes"])
        page.call("Page.reload")
        page.ready()
        self.wait(page, moved)
        page.tap("Start layout")
        page.see("Your draft is replaced.")
        page.tap("Cancel")
        self.equal(self.widgets(page), moved)
        page.tap("Start layout")
        page.tap("Start layout")
        self.wait(page, START)
        self.equal(page.errors, [])
        context.close()

    def test_resize(self):
        """resize by the corner, turn off and bring back"""
        context, page = self.fewer()
        page.tap("[data-widget=calendar]")
        page.drag(".sel .corner", -90, 0)
        self.wait(page, "exercise 3, reading 9, calendar 8, notes 12")
        page.tap("[data-widget=exercise]")
        page.tap("Turn off")
        page.until("""() => !document.querySelector("[data-widget=exercise]")""")
        self.equal(page.run("""() => document.querySelector(".tight .rw b").textContent"""), "Exercise", "it stays chosen")
        page.see("Turn on")
        page.tap("+ Exercise")
        page.until("""() => Boolean(document.querySelector("[data-widget=exercise]"))""")
        self.equal(page.run("""() => Boolean(document.querySelector(".wx"))"""), False)
        page.tap("+ Weather")
        page.until("""() => document.querySelector(".wx.sel")""")
        page.see("Always at the top right")
        page.tap("Turn off")
        page.until("""() => !document.querySelector(".wx")""")
        self.equal(page.errors, [])
        context.close()

    def test_keyboard(self):
        """the same with a keyboard"""
        context, page = self.fewer()
        focus = lambda w: page.run("(n) => document.querySelector(`[data-widget=${n}]`).focus()", w)
        focus("notes")
        page.key("ArrowUp")
        self.wait(page, "exercise 3, reading 9, notes 12, calendar 12")
        self.equal(page.run("() => document.activeElement.dataset.widget"), "notes")
        focus("calendar")
        page.key("ArrowLeft", True)
        self.wait(page, "exercise 3, reading 9, notes 12, calendar 8")
        focus("exercise")
        page.key("Delete")
        page.until("""() => !document.querySelector("[data-widget=exercise]")""")
        context.close()

    def test_widgets_page(self):
        """widgets switched off on the page Widgets are not in the preview, and not offered there"""
        context, page = self.open()
        page.go("widgets")
        page.tap("Use LeetCode")
        page.until("""() => document.querySelector("[data-focus=use-leetcode]").getAttribute("aria-checked") === "false" """)
        page.tap("Use Expenses")
        page.until("""() => document.querySelector("[data-focus=use-expenses]").getAttribute("aria-checked") === "false" """)
        page.go("dashboard")
        self.equal(self.widgets(page), FEWER)
        self.equal(page.run("""() => [...document.querySelectorAll(".cp")].map((c) => c.innerText)"""), ["+ Weather"])
        self.equal(page.run(CHOSEN), [1, "exercise", "Exercise"])
        context.close()

    def test_damaged(self):
        """a damaged draft gives the start layout and says so"""
        bad = {"items": [{"widget": "games", "x": 0, "y": 0, "w": 3, "h": 3}], "off": [], "weather": True}
        context, page = self.open([*sample_entries(self.app), {"kind": "layout", "id": "draft", "time": 5, "content": bad}])
        page.see("The saved draft was damaged")
        self.equal(self.widgets(page), START)
        context.close()

    def test_notes_fit(self):
        """as many notes as fit, and one that is too long is cut at the box"""
        note = lambda id, text, order: {"kind": "note", "id": id, "time": 5, "content": {"text": text, "done": False, "archived": False, "order": order}}
        context, page = self.open([note(f"n{i}", f"Note number {i}", i) for i in range(40)])
        a = page.run(INSIDE)
        self.assertTrue(2 < a["n"] < 12 and a["fits"], a)
        context.close()
        context, page = self.open([note("n", "A very long note about nothing. " * 80, 1), note("m", "Next", 2)])
        self.equal(page.run(INSIDE), {"n": 1, "fits": False})
        context.close()


if __name__ == "__main__":
    unittest.main()
