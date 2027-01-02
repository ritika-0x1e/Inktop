"""Notes: pencil, drag lines, archive, a second open page, failures and widths, with real touches and keys."""
import unittest

import chrome
from design_sample import ARCHIVED, NOTES
from notes_case import CURSOR, KEPT, LETTER, ROWS, STORED, NotesCase, paper


class Pencil(NotesCase):
    def test_pencil(self):
        """the pencil: under the first note, above the last visible one; done, not done, archive, put back, delete"""
        page = self.open(NOTES)
        shown = """() => [...document.querySelectorAll(".pen, .gr")].filter((b) => getComputedStyle(b).visibility === "visible").length"""
        self.equal(page.run(shown), 0)
        self.tap_letter(page, 2, 3)
        self.equal(page.run(shown), 2, "only on the note in use")
        page.tap("Change: Renew")
        page.tap("Done")
        page.until("""() => document.querySelectorAll(".paper li")[2].classList.contains("dn")""")
        page.until(f"""async () => (await ({KEPT})())[2][1] === true""")
        self.tap_letter(page, 2, 3)
        page.tap("Change: Renew")
        page.tap("Not done")
        page.until("""() => !document.querySelectorAll(".paper li")[2].classList.contains("dn")""")
        self.tap_letter(page, 2, 3)
        page.tap("Change: Renew")
        page.tap("Archive")
        page.see("Moved to the archive")
        page.until("""() => document.querySelectorAll(".paper li").length === 7""")
        page.tap("Archived notes")
        page.tap("Put back: Renew")
        page.see("Nothing archived")
        page.tap("Back")
        self.equal(page.run(ROWS)[2], "Renew the library card", "it comes back to its place")
        self.tap_letter(page, 3, 3)
        page.tap("Change: Call")
        page.tap("Delete")
        page.see("Delete this note?")
        page.tap("Cancel")
        self.equal(len(page.run(ROWS)), 8)
        self.tap_letter(page, 3, 3)
        page.tap("Change: Call")
        page.tap("Delete")
        page.tap("Delete")
        page.until("""() => document.querySelectorAll(".paper li").length === 7""")
        self.equal([t for t, _, _ in page.run(KEPT)], [n["content"]["text"] for n in NOTES if "Call" not in n["content"]["text"]])

    def test_pencil_place(self):
        """the bar opens under the first line, and above the last one that is visible"""
        page = self.open(paper(*(f"Note {i}" for i in range(1, 9))), height=300)
        where = """() => { const b = document.querySelector(".pop").getBoundingClientRect(), r = document.querySelector(".pop").parentElement.getBoundingClientRect(); return [b.top - r.bottom, r.top - b.bottom, b.bottom <= innerHeight]; }"""
        self.tap_letter(page, 0, 2)
        page.tap("Change: Note 1")
        self.equal(page.run(where)[0], 3)
        page.tap_at(200, 90)
        self.equal(page.run("""() => document.querySelector(".pop")"""), None, "a tap elsewhere closes it")
        page.run("""() => scrollTo(0, 0)""")
        self.tap_letter(page, 5, 2)
        page.tap_at(30, page.run(LETTER, 5, 2)[1])
        self.equal(page.run(where)[1:], [3, True])

    def test_drag(self):
        """dragging by the two lines, and the arrow keys on them"""
        page = self.open(paper("A", "B", "C", "D"))
        self.tap_letter(page, 0, 1)
        page.drag("Move: A.", 0, 32 * 2.2)
        self.rows(page, "B", "C", "A", "D")
        self.stored(page, "B", "C", "A", "D")
        self.tap_letter(page, 3, 1)
        page.drag("Move: D.", 0, -32 * 4)
        self.stored(page, "D", "B", "C", "A")
        self.tap_letter(page, 0, 1)
        page.drag("Move: D.", 0, 32 * 7)
        self.rows(page, "B", "C", "A", "D")
        self.stored(page, "B", "C", "A", "D")
        page.run("""() => document.querySelectorAll(".gr")[3].focus()""")
        page.key("ArrowUp")
        self.stored(page, "B", "C", "D", "A")
        page.key("ArrowUp")
        self.stored(page, "B", "D", "C", "A")

    def test_archived(self):
        """archived notes: the three dots open Delete, which asks"""
        page = self.open([*NOTES, *ARCHIVED], "notes/archive")
        page.tap("More: Measure")
        self.equal(page.run("""() => document.querySelector(".pop").innerText"""), "Delete")
        page.tap("Delete")
        page.see("Delete this note?")
        page.tap("Delete")
        page.until("""() => document.querySelectorAll(".rw").length === 2""")

    def test_other_page(self):
        """something arriving from another open page: seen at once, but the note being written keeps its text and cursor"""
        page = self.open(paper("One", "Two"))
        other = page.browser.send("Target.getTargetInfo", {"targetId": page.target})["targetInfo"]["browserContextId"]
        self.tap_letter(page, 0, 3)
        page.write("!")
        second = type("C", (), {"browser": page.browser, "id": other})
        there = chrome.Page(second, self.url + "#/notes", width=372)
        there.until(STORED, ["One!", "Two"])
        there.go("notes")
        self.tap_letter(there, 1, 3)
        there.write(" changed")
        there.until(STORED, ["One!", "Two changed"])
        self.tap_letter(there, 0, 2)
        there.write("XX")
        there.until(STORED, ["OnXXe!", "Two changed"])
        page.until("""() => document.querySelectorAll(".paper textarea")[1].value === "Two changed" """)
        self.equal(page.run(ROWS)[0], "One!")
        self.equal(page.run(CURSOR), [0, 4, 4])
        page.call("Page.bringToFront")
        page.write("?")
        self.stored(page, "One!?", "Two changed")

    def test_cannot_save(self):
        """when saving fails the text stays, a message says so, and it is kept as soon as that works again"""
        page = self.open(paper("One"))
        page.run("""() => { window.realPut = IDBObjectStore.prototype.put; IDBObjectStore.prototype.put = () => { throw new DOMException("full", "QuotaExceededError"); }; }""")
        self.tap_letter(page, 0, 3)
        page.write(" two")
        page.see("storage is full")
        self.rows(page, "One two")
        page.tap("Back")
        page.until("""() => Boolean(document.querySelector(".home"))""")
        page.run("() => { IDBObjectStore.prototype.put = window.realPut; }")
        page.tap("[data-focus=card-notes]")
        self.rows(page, "One two")
        self.stored(page, "One two")

    def test_reach(self):
        """small to the eye, large to the finger: 44 px high wherever nothing else is in the way"""
        page = self.open([*NOTES, *ARCHIVED])
        reach = """(name) => {
          const e = [...document.querySelectorAll("button, a")].find((x) => (x.getAttribute("aria-label") ?? x.innerText).startsWith(name) && getComputedStyle(x).visibility === "visible");
          const b = e.getBoundingClientRect(), x = b.left + b.width / 2;
          let top = b.top + b.height / 2, bottom = top;
          const mine = (y) => { const f = document.elementFromPoint(x, y); return f && (f === e || e.contains(f)); };
          while (mine(top - 0.5)) top -= 0.5;
          while (mine(bottom + 0.5)) bottom += 0.5;
          return bottom - top;
        }"""
        self.tap_letter(page, 3, 3)
        for name in ["Back", "Archived notes", "Change: Call", "Move: Call"]:
            self.assertGreaterEqual(page.run(reach, name), 43, name)
        page.tap("Change: Call")
        page.tap("Delete")
        for name in ["Cancel", "Delete"]:
            self.assertGreaterEqual(page.run(reach, name), 43, name)
        page.tap("Cancel")
        page.go("notes/archive")
        for name in ["Put back: Measure", "More: Measure"]:
            self.assertGreaterEqual(page.run(reach, name), 43, name)

    def test_widths(self):
        """at 360, 412 and 1100 px, and with text at 150 %: nothing sticks out, one column of 430 px at most"""
        larger = """() => document.addEventListener("DOMContentLoaded", () => { const s = new CSSStyleSheet(); s.replaceSync(":root { font-size: 150% }"); document.adoptedStyleSheets = [s]; })"""
        for width, column, before in [(360, 360, ()), (412, 412, ()), (1100, 430, ()), (360, 360, (larger,))]:
            context = self.browser.context()
            page = context.page(self.url, width=width, before=before)
            page.run("""async (e) => { await (await import("/Inktop/js/store.js")).mergeIn(e, []); }""", [*NOTES, *ARCHIVED])
            page.call("Page.reload")
            page.until("""() => document.readyState === "complete" && document.querySelector("main") && true""")
            page.ready()
            for route in ["notes", "notes/archive"]:
                page.go(route)
                self.equal(page.run("""() => { const b = document.querySelector(".tb").getBoundingClientRect(); return [b.left, b.width, document.documentElement.scrollWidth]; }"""),
                           [(width - column) // 2, column, width], f"{width} {route}")
                self.equal(page.run("""() => [...document.querySelectorAll("#app *")].filter((e) => { const b = e.getBoundingClientRect(), a = document.getElementById("app").getBoundingClientRect(); return b.width && (b.right > a.right + 0.5 || b.left < a.left - 0.5); }).length"""), 0, f"{width} {route}")
            context.close()

    def test_keyboard_room(self):
        """with little room, as above a phone's keyboard, the line being written stays in sight, under the bar"""
        page = self.open(paper(*(f"Note {i}" for i in range(1, 13))), height=320)
        page.run("() => scrollTo(0, 9999)")
        self.tap_letter(page, 11, 6)
        page.key("End")
        for i in range(4):
            page.key("Enter")
            page.write(f"More {i}")
        seen = """() => { const b = document.activeElement.getBoundingClientRect(); return b.top >= 46 && b.bottom <= innerHeight; }"""
        self.equal(page.run(seen), True)
        self.equal(page.run("""() => document.querySelector(".tb").getBoundingClientRect().top"""), 0, "the bar stays in place")


if __name__ == "__main__":
    unittest.main()
