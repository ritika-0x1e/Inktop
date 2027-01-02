"""Notes, written with real touches and keys at a phone's size."""
import unittest

from design_sample import NOTES
from notes_case import CURSOR, KEPT, NotesCase, paper


class Writing(NotesCase):
    def test_empty_page(self):
        """a tap on the empty page and on a line: the cursor is there, and what is typed is kept without a button"""
        page = self.open()
        page.tap_at(200, 600)
        self.equal(page.run(CURSOR), [0, 0, 0], "a tap on the free page goes to New note")
        page.write("Oil the hinge")
        self.rows(page, "Oil the hinge")
        self.stored(page, "Oil the hinge")
        page.key("Enter")
        self.equal(page.run(CURSOR), [1, 0, 0])
        page.write("Buy string")
        self.stored(page, "Oil the hinge", "Buy string")
        page.key("Enter")
        page.write("   ")
        page.tap("Back")
        page.until("""() => Boolean(document.querySelector(".home"))""")
        self.stored(page, "Oil the hinge", "Buy string")

    def test_middle(self):
        """a tap in the middle of a line writes there"""
        page = self.open(paper("First note", "Second note", "Third note"))
        self.tap_letter(page, 1, 6)
        self.equal(page.run(CURSOR), [1, 6, 6])
        page.write(" little")
        self.stored(page, "First note", "Second little note", "Third note")

    def test_enter(self):
        """Enter at the end, in the middle and at the start"""
        page = self.open(paper("One", "Two three", "Four"))
        self.tap_letter(page, 0, 3)
        page.key("Enter")
        self.equal(page.run(CURSOR), [1, 0, 0])
        self.rows(page, "One", "", "Two three", "Four")
        self.stored(page, "One", "Two three", "Four")
        page.write("New")
        self.stored(page, "One", "New", "Two three", "Four")
        self.tap_letter(page, 2, 4)
        page.key("Enter")
        self.equal(page.run(CURSOR), [3, 0, 0])
        self.stored(page, "One", "New", "Two ", "three", "Four")
        page.key("Backspace")
        self.equal(page.run(CURSOR), [2, 4, 4], "joined again, with the cursor at the seam")
        self.stored(page, "One", "New", "Two three", "Four")
        self.tap_letter(page, 0, 0)
        page.key("Home")
        page.key("Enter")
        self.equal(page.run(CURSOR), [0, 0, 0])
        page.write("Zero")
        self.stored(page, "Zero", "One", "New", "Two three", "Four")
        self.tap_letter(page, 4, 4)
        page.key("End")
        page.key("Enter")
        self.equal(page.run(CURSOR), [5, 0, 0], "after the last note Enter goes to New note")
        page.write("Five")
        self.stored(page, "Zero", "One", "New", "Two three", "Four", "Five")

    def test_backspace(self):
        """Backspace at the start and in an empty note"""
        page = self.open(paper("One", "Two", "Three"))
        self.tap_letter(page, 0, 0)
        page.key("Home")
        page.key("Backspace")
        self.rows(page, "One", "Two", "Three")
        self.tap_letter(page, 1, 3)
        for _ in range(3):
            page.key("Backspace")
        self.rows(page, "One", "", "Three")
        page.key("Backspace")
        self.rows(page, "One", "Three")
        self.equal(page.run(CURSOR), [0, 3, 3])
        self.equal(page.run("""() => document.querySelector("dialog")"""), None, "without a question")
        self.stored(page, "One", "Three")
        page.call("Page.reload")
        page.ready()
        self.rows(page, "One", "Three")

    def test_join_done(self):
        """joining keeps the text of both, also with line breaks and a note that is done"""
        entries = paper("Kept\nsecond line", "Added")
        entries[0]["content"]["done"] = True
        page = self.open(entries)
        self.tap_letter(page, 1, 0)
        page.key("Home")
        page.key("Backspace")
        self.equal(page.run(CURSOR), [0, 16, 16])
        self.stored(page, "Kept\nsecond lineAdded")
        self.equal(page.run(KEPT), [["Kept\nsecond lineAdded", True, False]])

    def test_long(self):
        """a long text: on the ruled lines, one dot, and nothing jumps when it is tapped or written on"""
        page = self.open(NOTES)
        look = """() => [...document.querySelectorAll(".paper li")].map((l) => { const b = l.getBoundingClientRect(); return [b.top, b.height]; })"""
        before = page.run(look)
        self.equal([h for _, h in before], [64, *[32] * 7])
        first = page.run("""() => document.querySelector(".paper li").getBoundingClientRect().top - document.querySelector(".paper").getBoundingClientRect().top - 1""")
        self.equal(first, 44)
        self.tap_letter(page, 0, 50)
        self.equal(page.run(CURSOR), [0, 50, 50], "the unseen copy and the field break at the same places")
        self.equal(page.run(look), before)
        self.tap_letter(page, 0, 72)
        page.key("End")
        page.write(" and does not slip off the narrow shelf by the window")
        page.until("""() => document.querySelector(".paper li").getBoundingClientRect().height === 128""")
        self.equal(page.run("""() => [...document.querySelectorAll(".paper textarea")].filter((f) => f.scrollHeight > f.clientHeight + 1).length"""), 0)

    def test_dots(self):
        """every dot is the same, in the middle of the margin; the pencil stands there only on a note in use that is not empty"""
        page = self.open(NOTES)
        look = """() => [...document.querySelectorAll(".paper li")].map((l) => {
          const middle = (e) => { const b = e.getBoundingClientRect(); return b.left + b.width / 2 - l.getBoundingClientRect().left; };
          const dot = l.querySelector(".bu"), pencil = l.querySelector(".pen"), s = getComputedStyle(dot), p = getComputedStyle(pencil);
          return [s.visibility, p.visibility, middle(dot), middle(pencil.firstChild), s.width, s.backgroundColor, s.boxShadow];
        })"""
        dot, used = [[*seen, 22, 22, "6px", "rgb(34, 34, 34)", "none"] for seen in (["visible", "hidden"], ["hidden", "visible"])]
        self.equal(page.run(look), [dot] * 8)
        self.tap_letter(page, 1, 3)
        self.equal(page.run(look), [dot, used, *[dot] * 6], "a done note")
        page.tap(".paper li:last-child textarea")
        self.equal(page.run(look), [dot] * 8, "New note, tapped but empty")
        page.write("x")
        self.equal(page.run(look), [*[dot] * 7, used, dot])
        page.key("Enter")
        self.equal(page.run(look), [dot] * 9)
        self.tap_letter(page, 2, 5)
        page.key("End")
        page.key("Enter")
        self.equal(page.run(look), [dot] * 10, "an empty line in between")

    def test_leave_at_once(self):
        """type and leave at once, by the arrow and by the browser; reload while writing"""
        page = self.open()
        for text, leave in [("By arrow", lambda: page.tap("Back")), ("By browser", lambda: page.run("() => { history.back(); }"))]:
            page.go("")
            page.tap("[data-focus=card-notes]")
            page.tap_at(200, 700)
            page.write(text)
            leave()
            page.until("""() => Boolean(document.querySelector(".home"))""")
            page.see(text)
        page.tap("[data-focus=card-notes]")
        page.tap_at(200, 700)
        page.write("By reload")
        page.call("Page.reload")
        page.until("""() => document.readyState === "complete" && document.querySelector(".paper") && true""")
        page.ready()
        self.rows(page, "By arrow", "By browser", "By reload")
        self.stored(page, "By arrow", "By browser", "By reload")
        self.equal(page.run("() => localStorage.getItem('inktop-daily-left')"), None)

    def test_composing(self):
        """a word that a phone's keyboard is still composing is left alone, and Enter after it works"""
        page = self.open(paper("One", "Two"))
        self.tap_letter(page, 0, 3)
        for part in [" m", " mo", " mor", " more"]:
            page.call("Input.imeSetComposition", {"text": part, "selectionStart": len(part), "selectionEnd": len(part)})
        self.rows(page, "One more", "Two")
        self.equal(page.run(CURSOR), [0, 8, 8])
        page.call("Input.insertText", {"text": " more"})
        page.key("Enter")
        self.rows(page, "One more", "", "Two")
        self.stored(page, "One more", "Two")

    def test_only_beforeinput(self):
        """Enter and Backspace also work when no key arrives, as on many Android keyboards"""
        page = self.open(paper("One two"))
        self.tap_letter(page, 0, 4)
        tell = """(type) => document.activeElement.dispatchEvent(new InputEvent("beforeinput", { inputType: type, bubbles: true, cancelable: true }))"""
        self.equal(page.run(tell, "insertLineBreak"), False)
        self.rows(page, "One ", "two")
        self.equal(page.run(tell, "deleteContentBackward"), False)
        self.rows(page, "One two")
        self.equal(page.run(tell, "insertParagraph"), False)
        self.rows(page, "One ", "two")

    def test_paste(self):
        """pasted text with line breaks stays one note, with one dot"""
        page = self.open()
        page.tap_at(200, 600)
        page.run("""() => { document.execCommand("insertText", false, "one\\ntwo\\nthree"); }""")
        self.rows(page, "one\ntwo\nthree")
        self.stored(page, "one\ntwo\nthree")
        self.equal(page.run("""() => [document.querySelectorAll(".bu").length, document.querySelector(".paper li").offsetHeight]"""), [2, 96])


if __name__ == "__main__":
    unittest.main()
