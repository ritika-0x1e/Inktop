"""Using the app as a person would: by tapping and typing."""
import json
import tempfile
import time
import unittest
from pathlib import Path

from common import BrowserCase, shared
from sample import sample_backup, sample_entries

STREAK = """() => document.querySelector(".big-number b").textContent"""
STREAK_IS = """(n) => document.querySelector(".big-number b").textContent === n"""
ORDER_IS = r"""(o) => document.querySelector(".notes").innerText.replace(/\s+/g, "") === o"""
HOME = """() => Boolean(document.querySelector(".home"))"""
NOTES_ARE = """(n) => document.querySelectorAll(".note").length === n"""
FIELD = "(s) => document.querySelector(s)?.value"
THEME = "() => document.documentElement.className"


def add_note(page, text):
    page.tap("Add")
    page.type("#text", text)
    page.tap("Save")
    page.until("""() => location.hash === "#/notes" && Boolean(document.querySelector(".notes"))""")


def note_texts(page):
    return page.run("""() => [...document.querySelectorAll(".notes .text")].map((e) => e.textContent)""")


def kept(page):
    return page.run("""() => new Promise((resolve) => {
      indexedDB.open("inktop-daily-data").onsuccess = (e) => {
        e.target.result.transaction("entries").objectStore("entries").getAll().onsuccess = (r) => {
          e.target.result.close();
          resolve(r.target.result);
        };
      };
    })""")


def saved(folder):
    for _ in range(200):
        done = [f for f in folder.iterdir() if f.suffix != ".crdownload"]
        if done and done[0].stat().st_size:
            return done[0].name, done[0].read_bytes().decode()
        time.sleep(0.025)
    raise AssertionError("nothing was downloaded")


class Use(BrowserCase):
    def write(self, name, text):
        (self.temp / name).write_bytes(text.encode())
        return self.temp / name

    def restore_sample(self, page):
        self.restore(page, self.write("sample.txt", sample_backup(self.app)))

    def folder(self):
        return Path(tempfile.mkdtemp(prefix="down-", dir=self.temp))

    def test_notes(self):
        """notes: add, done, edit, archive, put back, delete"""
        context, page = self.fresh()
        page.tap(".tile.notes")
        add_note(page, "First")
        add_note(page, "Second")
        self.equal(note_texts(page), ["First", "Second"])
        page.tap("Change: First")
        page.tap("Done")
        page.until("""() => document.querySelector(".note.done s")?.textContent === "First" """)
        self.equal(note_texts(page), ["First", "Second"], "a done note keeps its place")
        page.tap("Change: Second")
        page.tap("Edit")
        page.type("#text", "Second, longer")
        page.tap("Save")
        page.see("Second, longer")
        page.tap("Back")
        page.until(HOME)
        self.equal(page.run("""() => [...document.querySelectorAll(".short-notes li")].map((e) => e.textContent)"""), ["Second, longer"], "the home shows open notes only")
        page.tap(".tile.notes")
        page.tap("Change: First")
        page.tap("Not done")
        page.until("""() => !document.querySelector(".note.done")""")
        page.tap("Change: First")
        page.tap("Archive")
        page.until(NOTES_ARE, 1)
        page.tap("Archive")
        page.tap("Put back: First")
        page.see("The archive is empty")
        page.tap("Back")
        self.equal(note_texts(page), ["First", "Second, longer"], "it comes back to its old place")
        page.tap("Change: First")
        page.tap("Delete")
        page.tap("Cancel")
        self.equal(len(note_texts(page)), 2)
        page.tap("Change: First")
        page.tap("Delete")
        page.see("Delete this note?")
        page.tap("Delete")
        page.until(NOTES_ARE, 1)
        marks = [e for e in kept(page) if e.get("deleted")]
        self.equal(len(marks), 1)
        self.assertNotIn("content", marks[0], "the text of a deleted note is gone")
        self.equal(page.errors, [])
        context.close()

    def test_empty_note(self):
        """notes: an empty one is not saved, Cancel keeps nothing"""
        context, page = self.fresh()
        page.go("notes")
        page.tap("Add")
        page.type("#text", "   ")
        page.tap("Save")
        page.see("Write something first.")
        page.type("#text", "Not this one")
        page.tap("Cancel")
        page.see("Nothing here yet")
        context.close()

    def test_note_bar(self):
        """notes: the bar opens under the note, and above it on the last visible line"""
        context, page = self.fresh(height=420)
        self.restore_sample(page)
        page.go("notes")
        where = """() => {
          const bar = document.querySelector(".note-bar").getBoundingClientRect();
          const row = document.querySelector(".note-bar").parentElement.getBoundingClientRect();
          return { under: bar.top >= row.bottom, above: bar.bottom <= row.top, covered: bar.bottom > document.querySelector(".bottom-bar").getBoundingClientRect().top };
        }"""
        page.run("() => scrollTo(0, 200)")
        page.tap("Change: Return the ladder")
        self.equal(page.run(where), {"under": True, "above": False, "covered": False})
        page.run("""() => {
          const row = document.querySelector('[data-id="n5"]').getBoundingClientRect();
          scrollBy(0, row.bottom - document.querySelector(".bottom-bar").getBoundingClientRect().top + 4);
          document.querySelector('[data-id="n5"] .margin').click();
        }""")
        self.equal(page.run(where), {"under": False, "above": True, "covered": False})
        page.tap(".sheet h1")
        self.equal(page.run("""() => document.querySelector(".note-bar")"""), None, "a tap elsewhere closes it")
        context.close()

    def test_note_order(self):
        """notes: order by dragging and by keyboard, and it stays"""
        context, page = self.fresh()
        page.go("notes")
        for text in ["A", "B", "C", "D"]:
            add_note(page, text)
        line = page.run("""() => document.querySelector(".note").offsetHeight""")
        page.drag(".note:nth-child(1) .grip", 0, line * 2.3)
        page.until(ORDER_IS, "BCAD")
        page.drag(".note:nth-child(4) .grip", 0, -line * 4)
        page.until(ORDER_IS, "DBCA")
        page.run("""() => document.querySelector(".note:nth-child(2) .grip").focus()""")
        page.key("ArrowDown")
        page.until(ORDER_IS, "DCBA")
        self.equal(page.run("""() => document.activeElement.closest(".note")?.innerText.trim()"""), "B", "the focus goes with the note")
        page.key("ArrowDown")
        page.until(ORDER_IS, "DCAB")
        page.open(self.url + "?again#/notes")
        self.equal(note_texts(page), ["D", "C", "A", "B"])
        self.equal(page.errors, [])
        context.close()

    def test_html(self):
        """text that looks like HTML stays text, everywhere"""
        context, page = self.fresh()
        nasty = '<img src=x onerror="window.hit=1"><script>window.hit=1</script>&amp;'
        entry = lambda kind, id, content: {"kind": kind, "id": id, "time": 5, "content": content}
        entries = [
            *sample_entries(self.app),
            entry("event-type", '"><b>/#?%', {"name": nasty, "symbol": "star", "hideOnLock": False, "order": 1}),
            entry("event", "<i>/#?%", {"name": nasty, "type": '"><b>/#?%', "date": "2026-12-27", "repeat": "never"}),
            entry("note", "<u>/#?%", {"text": nasty, "done": False, "archived": False, "order": 1}),
            entry("note", "in-archive", {"text": nasty, "done": False, "archived": True, "order": 1}),
        ]
        self.restore(page, self.write("nasty.txt", sample_backup(self.app, entries, [nasty])))
        for route in ["", "notes", "notes/archive", "calendar", "types", "event/new/2026-12-27", "dashboard", "settings"]:
            page.go(route)
            self.equal(page.run("""() => [window.hit ?? 0, document.querySelectorAll("img, #app script, #app u, #app i:not(.guides i)").length]"""), [0, 0], route)
        page.go("notes")
        self.equal(note_texts(page)[0], nasty)
        page.tap("Change: <img")
        page.tap("Edit")
        self.equal(page.until(FIELD, "#text"), nasty, "ids with odd characters can be opened")
        page.go("calendar/2026-12-27")
        page.tap(".event")
        self.equal(page.until(FIELD, "#name"), nasty)
        self.equal(page.errors, [])
        context.close()

    def test_exercise(self):
        """exercise: today, another day, reset, and no day of the future"""
        context, page = self.fresh()
        page.tap(".tile.exercise")
        self.equal(page.run("""() => document.querySelectorAll(".square").length"""), 30)
        self.equal(page.run("""() => [...document.querySelectorAll(".square")].at(-1).getAttribute("aria-label")"""), "27 December, today", "the last day is today")
        page.tap("26 December")
        page.tap("25 December")
        page.until(STREAK_IS, "2")
        page.tap("Done today")
        page.until(STREAK_IS, "3")
        page.see("3 of 27")
        page.tap("Reset streak")
        page.tap("Cancel")
        self.equal(page.run(STREAK), "3")
        page.tap("Reset streak")
        page.see("it will say 1")
        page.tap("Reset")
        page.until(STREAK_IS, "1")
        self.equal(page.run("""() => document.querySelectorAll(".square.on").length"""), 3, "the history stays")
        page.tap("Done today")
        page.until(STREAK_IS, "0")
        self.equal(page.errors, [])
        context.close()

    def test_midnight(self):
        """midnight: the page turns to the new day, and a late tap marks nothing"""
        context, page = self.fresh(now="2026-12-31T23:59:50")
        page.go("exercise")
        page.tap("Done today")
        page.until(STREAK_IS, "1")
        page.run("""() => window.setClock("2027-01-01T00:00:05")""")
        page.tap("Done today")
        page.see("A new day has begun")
        page.until("""() => document.querySelector(".square.now").getAttribute("aria-label") === "1 January, today" """)
        self.equal(page.run(STREAK), "1", "yesterday still counts")
        self.equal([[e["id"], e["content"]["done"]] for e in kept(page)], [["2026-12-31", True]])
        page.go("")
        page.run("""() => { window.setClock("2027-01-02T08:00:00"); document.dispatchEvent(new Event("visibilitychange")); }""")
        page.see("Saturday")
        context.close()

    def test_midnight_form(self):
        """midnight: a form that is open keeps what was typed"""
        context, page = self.fresh(now="2026-12-31T23:59:50")
        page.go("notes/new")
        page.type("#text", "Half a thought")
        page.run("""() => { window.setClock("2027-01-01T00:00:05"); document.dispatchEvent(new Event("visibilitychange")); }""")
        self.equal(page.run(FIELD, "#text"), "Half a thought")
        context.close()

    def test_calendar(self):
        """calendar: add, repeat, edit, delete, change month, week start"""
        context, page = self.fresh()
        page.tap(".tile.calendar")
        page.tap("31 December")
        page.tap("Add event")
        page.type("#name", "Rent")
        page.tap("Bill due")
        page.tap("Every month")
        page.see("In shorter months it falls on the last day.")
        self.equal(page.run(FIELD, "#date"), "2026-12-31", "the chosen day is filled in")
        page.tap("Save")
        page.until("""() => location.hash === "#/calendar/2026-12-31" && Boolean(document.querySelector(".event"))""")
        page.tap("Next month")
        page.tap("Next month")
        page.see("28 Feb")
        page.tap("Back to this month")
        page.tap(".event")
        page.type("#name", "Rent, new")
        page.tap("Every year")
        page.set("#date", "2028-02-29")
        page.see("In other years it falls on 28 February.")
        page.tap("Save")
        page.see("Nothing this month.")
        page.go("calendar/2029-02")
        page.see("28 Feb")
        page.see("Rent, new")
        page.tap(".event")
        page.tap("Delete event")
        page.see("every month and year")
        page.tap("Delete")
        page.see("Nothing this month.")
        page.go("settings")
        page.tap("Sunday")
        page.go("calendar")
        self.equal(page.run("""() => document.querySelector(".names span").textContent"""), "Sun")
        self.equal(page.errors, [])
        context.close()

    def test_event_types(self):
        """event types: an own one starts hidden, one in use asks about its events"""
        context, page = self.fresh()
        self.restore_sample(page)
        page.go("calendar")
        page.tap("Types")
        page.tap("New type")
        self.equal(page.until("""() => document.querySelector("[role=switch]")?.checked"""), True)
        page.type("#name", "Class")
        page.tap(".choice input[aria-label='Empty diamond']")
        page.tap("Save")
        page.see("Class")
        page.tap("Holiday")
        page.tap("Delete type")
        page.see("2 events use this type")
        page.tap("Delete type")
        page.see("Choose one first.")
        page.tap("Class")
        page.tap("Delete type")
        gone = """(name) => location.hash === "#/types" && !document.body.innerText.includes(name)"""
        page.until(gone, "Holiday")
        entries = kept(page)
        own = next(e["id"] for e in entries if e.get("content", {}).get("name") == "Class")
        self.equal([e["content"]["type"] for e in entries if e["id"] in ("e3", "e4")], [own, own])
        page.tap("Class")
        page.tap("Delete type")
        page.tap("Delete them too")
        page.tap("Delete type")
        page.until(gone, "Class")
        self.equal([e.get("deleted") for e in kept(page) if e["id"] in ("e3", "e4")], [True, True])
        self.equal(page.errors, [])
        context.close()

    def test_back(self):
        """the browser's own back button, and Back after a reload"""
        context, page = self.fresh()
        at = lambda route: page.until("""(h) => location.hash.replace("#/", "") === h && true""", route)
        back = lambda: page.run("() => { history.back(); }")
        page.tap(".tile.calendar")
        page.tap("Types")
        page.tap("Birthday")
        back()
        at("types")
        page.see("Event types")
        back()
        at("calendar")
        page.tap("Next month")
        page.tap("Next month")
        back()
        page.until(HOME, why="months are not steps back")
        page.tap(".tile.notes")
        page.tap("Archive")
        page.call("Page.reload")
        page.ready()
        page.tap("Back")
        at("notes")
        page.open(self.url + "?direct#/types/new")
        page.tap("Cancel")
        at("types")
        page.go("notes")
        add_note(page, "To delete")
        page.tap("Change: To delete")
        page.tap("Delete")
        page.see("Delete this note?")
        back()
        page.until("""() => !document.querySelector("dialog")""", why="a question goes away with its page")
        for odd in ["nothing/here", "notes/edit/none", "calendar/9999-99", "types/edit/%E0%A4%A"]:
            page.run("""(r) => { location.hash = "#/" + r; }""", odd)
            page.until("""() => Boolean(document.querySelector("main"))""")
        self.equal(page.errors, [])
        context.close()

    def test_widgets(self):
        """widgets and look: off means off the home, the choice is there at the next opening"""
        context, page = self.fresh()
        tiles = """() => [...document.querySelectorAll(".tile")].map((t) => t.classList[1])"""
        self.equal(page.run(tiles), ["exercise", "calendar", "notes"])
        page.go("settings")
        page.tap("LeetCode")
        page.tap("Expenses")
        page.tap("Exercise")
        page.tap("Dark")
        page.until("""() => document.documentElement.className === "dark" """)
        page.go("")
        self.equal(page.run(tiles), ["leetcode", "calendar", "expenses", "notes"])
        page.see("Not connected yet")
        page.tap(".tile.leetcode")
        page.see("What is missing")
        page.call("Page.reload")
        page.ready()
        self.equal(page.run(THEME), "dark")
        context.close()

    def test_back_up(self):
        """back up, and restore into an empty app: the same data"""
        context_one, one = self.fresh()
        folder = self.folder()
        context_one.downloads(folder)
        damaged = self.write("with-damage.txt", sample_backup(self.app, damaged=["a broken line"]))
        self.restore(one, damaged)
        one.see("1 line could not be read")
        one.go("notes")
        one.tap("Change: Call the electrician")
        one.tap("Delete")
        one.see("Delete this note?")
        one.tap("Delete")
        one.until("""() => !document.body.innerText.includes("electrician")""")
        one.go("settings")
        one.tap("Back up")
        name, text = saved(folder)
        self.equal(name, "inktop-daily-backup-2026-12-27.txt")
        context_two, two = self.fresh()
        from_one = self.write("from-one.txt", text)
        two.go("settings")
        two.file("#restore-file", from_one)
        two.see("7 notes, 2 in the archive")
        two.tap("Cancel")
        self.equal(len(kept(two)), 0, "looking changes nothing")
        self.restore(two, from_one)
        self.equal(kept(two), kept(one))
        # The older backup brings nothing back.
        two.file("#restore-file", damaged)
        two.see("Changed here since, stays as it is: 1")
        two.tap("Restore")
        two.go("notes")
        self.assertNotIn("Call the electrician", note_texts(two))
        self.equal([*one.errors, *two.errors], [])
        self.equal(self.js("(text) => M.data.readFile(text).damaged[0]", text), "a broken line")
        context_one.close()
        context_two.close()

    def test_wrong_files(self):
        """files that are not ours or too new change nothing"""
        context, page = self.fresh()
        page.go("settings")
        for name, text, field, answer in [
            ("a.txt", "hello", "#restore-file", "This is not a backup of Daily"),
            ("b.txt", '{"format":"inktop-daily","version":99}\n', "#restore-file", "from a newer version of Daily"),
            ("c.json", "{", "#import-file", "This is not a settings file"),
            ("d.json", '{"format":"inktop-daily-settings","version":99}', "#import-file", "from a newer version of Daily"),
            ("e.json", '{"format":"inktop-daily-settings","version":1,"theme":"pink"}', "#import-file", "theme must be"),
        ]:
            page.file(field, self.write(name, text))
            page.see(answer)
        self.equal(len(kept(page)), 0)
        context.close()

    def test_export(self):
        """settings: export, change, import again"""
        context, page = self.fresh()
        folder = self.folder()
        context.downloads(folder)
        page.go("settings")
        page.tap("Export settings")
        text = saved(folder)[1]
        self.equal(json.loads(text), json.loads(shared("config.example.json")))
        page.tap("Sunday")
        page.file("#import-file", self.write("s.json", text))
        page.see("Week starts on Monday")
        page.tap("Use")
        page.until("""() => document.querySelector('input[value="monday"]').checked""")
        context.close()

    def test_two_pages(self):
        """two open pages: a change in one shows in the other"""
        context, page = self.fresh()
        other = context.page(self.url + "#/notes")
        page.call("Page.bringToFront")
        page.go("notes")
        add_note(page, "Seen twice")
        other.see("Seen twice")
        other.call("Page.bringToFront")
        other.go("notes/new")
        other.type("#text", "Being typed")
        page.call("Page.bringToFront")
        add_note(page, "Another")
        other.call("Page.bringToFront")
        self.equal(other.run(FIELD, "#text"), "Being typed")
        other.tap("Save")
        other.until(NOTES_ARE, 3)
        context.close()


if __name__ == "__main__":
    unittest.main()
