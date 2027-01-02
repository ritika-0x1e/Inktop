"""Using the app as a person would: by tapping and typing."""
import json
import tempfile
import time
import unittest
from pathlib import Path

from common import BrowserCase, shared
from sample import sample_backup, sample_entries

STREAK = """() => document.querySelector(".hero .n").textContent"""
STREAK_IS = """(n) => document.querySelector(".hero .n").textContent === n"""
HOME = """() => Boolean(document.querySelector(".home"))"""
NOTES_ARE = """(n) => document.querySelectorAll(".paper li").length === n + 1"""
FIELD = "(s) => document.querySelector(s)?.value"
THEME = "() => document.documentElement.className"


NEW_NOTE = ".paper li:last-child textarea"


def add_note(page, text):
    page.tap(NEW_NOTE)
    page.write(text)
    page.until("""async (t) => { const { load } = await import("/Inktop/js/store.js"); return (await load()).entries.some((e) => e.content?.text === t); }""", text)


def note_texts(page):
    return page.run("""() => [...document.querySelectorAll(".paper textarea")].map((e) => e.value).slice(0, -1)""")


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

    def test_html(self):
        """text that looks like HTML stays text, everywhere"""
        context, page = self.fresh()
        nasty = '<img src=x onerror="window.hit=1"><script>window.hit=1</script>&amp;'
        entry = lambda kind, id, content: {"kind": kind, "id": id, "time": 5, "content": content}
        entries = [
            *sample_entries(self.app),
            entry("event-type", '"><mark>/#?%', {"name": nasty, "symbol": "star", "order": 1}),
            entry("event", "<mark>e/#?%", {"name": nasty, "type": '"><mark>/#?%', "date": "2026-12-27", "repeat": "never"}),
            entry("note", "<mark>n/#?%", {"text": nasty, "done": False, "archived": False, "order": 1}),
            entry("note", "in-archive", {"text": nasty, "done": False, "archived": True, "order": 1}),
        ]
        self.restore(page, self.write("nasty.txt", sample_backup(self.app, entries, [nasty])))
        for route in ["", "notes", "notes/archive", "calendar", "types", "event/new/2026-12-27", "dashboard", "settings", "backup"]:
            page.go(route)
            self.equal(page.run("""() => [window.hit ?? 0, document.querySelectorAll("img, #app script, #app mark").length]"""), [0, 0], route)
        page.go("notes")
        self.equal(note_texts(page)[0], nasty)
        page.go("calendar/2026-12-27")
        page.tap(".ls .rw")
        self.equal(page.until(FIELD, "#name"), nasty)
        self.equal(page.errors, [])
        context.close()

    def test_exercise(self):
        """exercise: today, another day, reset, and no day of the future"""
        context, page = self.fresh()
        page.tap("[data-focus=card-exercise]")
        self.equal(page.run("""() => document.querySelectorAll(".eg button").length"""), 30)
        self.equal(page.run("""() => [...document.querySelectorAll(".eg button")].at(-1).getAttribute("aria-label")"""), "27 December, today", "the last day is today")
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
        self.equal(page.run("""() => document.querySelectorAll(".eg .dd").length"""), 3, "the history stays")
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
        page.until("""() => document.querySelector(".eg .t").getAttribute("aria-label") === "1 January, today" """)
        self.equal(page.run(STREAK), "1", "yesterday still counts")
        self.equal([[e["id"], e["content"]["done"]] for e in kept(page)], [["2026-12-31", True]])
        page.go("")
        page.run("""() => { window.setClock("2027-01-02T08:00:00"); document.dispatchEvent(new Event("visibilitychange")); }""")
        page.see("Saturday")
        context.close()

    def test_midnight_form(self):
        """midnight: a form that is open keeps what was typed"""
        context, page = self.fresh(now="2026-12-31T23:59:50")
        page.go("event/new/2026-12-31")
        page.type("#name", "Half a thought")
        page.run("""() => { window.setClock("2027-01-01T00:00:05"); document.dispatchEvent(new Event("visibilitychange")); }""")
        self.equal(page.run(FIELD, "#name"), "Half a thought")
        context.close()

    def test_calendar(self):
        """calendar: add, repeat, edit, delete, change month, week start"""
        context, page = self.fresh()
        page.tap("[data-focus=card-calendar]")
        page.tap("31 December")
        page.tap("Add event")
        page.type("#name", "Rent")
        page.tap("Bill due")
        page.tap("Monthly")
        page.see("In shorter months it begins on the last day.")
        self.equal(page.run(FIELD, "#date"), "2026-12-31", "the chosen day is filled in")
        page.tap("Save")
        page.until("""() => location.hash === "#/calendar/2026-12-31" && Boolean(document.querySelector(".ls .rw"))""")
        page.tap("Next month")
        page.tap("Next month")
        page.see("28 Feb")
        page.tap("Month before")
        page.tap("Month before")
        page.tap(".ls .rw")
        page.type("#name", "Rent, new")
        page.tap("Yearly")
        page.set("#date", "2028-02-29")
        page.see("In other years it begins on 28 February.")
        page.tap("Save")
        page.see("Nothing this month")
        page.go("calendar/2029-02")
        page.see("28 Feb")
        page.see("Rent, new")
        page.tap(".ls .rw")
        page.tap("Delete")
        page.see("every month and year")
        page.tap("Delete")
        page.see("Nothing this month")
        page.go("week-start")
        page.tap("Sunday")
        page.until("""() => document.querySelector("[value=sunday]").checked""")
        page.go("calendar")
        self.equal(page.run("""() => document.querySelector(".cal i").textContent"""), "Sun")
        self.equal(page.errors, [])
        context.close()

    def test_event_types(self):
        """event types: make one, one in use asks about its events"""
        context, page = self.fresh()
        self.restore_sample(page)
        page.go("calendar")
        page.tap("Event types")
        page.tap("New type")
        page.type("#name", "Class")
        page.tap("[value=diamond-empty]")
        page.tap("Save")
        page.see("Class")
        page.tap("Holiday")
        page.tap("Delete")
        page.see("2 events use this type")
        page.tap("Delete")
        page.see("Choose one first.")
        page.tap("Class")
        page.tap("Delete")
        gone = """(name) => location.hash === "#/types" && !document.body.innerText.includes(name)"""
        page.until(gone, "Holiday")
        entries = kept(page)
        own = next(e["id"] for e in entries if e.get("content", {}).get("name") == "Class")
        self.equal([e["content"]["type"] for e in entries if e["id"] in ("e3", "e4")], [own, own])
        page.tap("Class")
        page.tap("Delete")
        page.tap("[value=delete]")
        page.tap(".dlg .k")
        page.until(gone, "Class")
        self.equal([e.get("deleted") for e in kept(page) if e["id"] in ("e3", "e4")], [True, True])
        self.equal(page.errors, [])
        context.close()

    def test_back(self):
        """the browser's own back button, and Back after a reload"""
        context, page = self.fresh()
        at = lambda route: page.until("""(h) => location.hash.replace("#/", "") === h && true""", route)
        back = lambda: page.run("() => { history.back(); }")
        page.tap("[data-focus=card-calendar]")
        page.tap("Event types")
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
        page.tap("[data-focus=card-notes]")
        page.tap("Archived notes")
        page.call("Page.reload")
        page.ready()
        page.tap("Back")
        at("notes")
        page.open(self.url + "?direct#/types/new")
        page.tap("Back")
        at("types")
        page.go("notes")
        add_note(page, "To delete")
        page.tap(".paper textarea")
        page.tap("Change: To delete")
        page.tap("Delete")
        page.see("Delete this note?")
        back()
        page.until("""() => !document.querySelector("dialog")""", why="a question goes away with its page")
        for odd in ["nothing/here", "calendar/9999-99", "types/edit/%E0%A4%A"]:
            page.run("""(r) => { location.hash = "#/" + r; }""", odd)
            page.until("""() => Boolean(document.querySelector("main"))""")
        self.equal(page.errors, [])
        context.close()

    def test_widgets(self):
        """widgets and look: off means off the home, the choice is there at the next opening"""
        context, page = self.fresh()
        cards = """() => [...document.querySelectorAll("a.card")].map((t) => t.dataset.focus.slice(5))"""
        self.equal(page.run(cards), ["leetcode", "exercise", "calendar", "expenses", "notes"])
        page.go("widgets")
        self.equal(page.run("""() => [...document.querySelectorAll("[role=switch][aria-checked=false]")].map((s) => s.dataset.focus)"""), ["lock-expenses", "use-weather", "lock-weather"])
        page.tap("Use Exercise")
        page.until("""() => document.querySelector("[data-focus=use-exercise]").getAttribute("aria-checked") === "false" """)
        page.tap("Notes on the lock screen")
        page.until("""() => document.querySelector("[data-focus=lock-notes]").getAttribute("aria-checked") === "false" """)
        self.equal(sorted([[e["id"], e["content"]["use"], e["content"]["lock"]] for e in kept(page)]), [["exercise", False, True], ["notes", True, False]])
        page.tap("Back")
        page.see("5 of 6 on")
        page.tap("Look")
        page.tap("Dark")
        page.until("""() => document.documentElement.className === "dark" """)
        page.go("")
        self.equal(page.run(cards), ["leetcode", "calendar", "expenses", "notes"])
        self.equal(page.run("""() => { const w = (s) => document.querySelector(s).offsetWidth; return w("[data-focus=card-leetcode]") === w("[data-focus=card-calendar]"); }"""), True, "alone it has the full width")
        page.tap("[data-focus=card-expenses]")
        page.see("Needs Google Drive")
        page.tap("Connect")
        page.see("Google Drive comes with the next build.")
        page.call("Page.reload")
        page.ready()
        self.equal(page.run(THEME), "dark")
        context.close()

    def test_leetcode(self):
        """the user name: refused, saved, exported, removed, and nothing is asked from anywhere"""
        context, page = self.fresh()
        folder = self.folder()
        context.downloads(folder)
        page.see("Add your user name")
        page.tap("[data-focus=card-leetcode]")
        page.tap("#user")
        page.write("some one")
        page.tap("Save")
        page.see("only letters, digits")
        page.type("#user", "some_one-1")
        page.tap("Save")
        page.until(HOME)
        page.see("Not checked yet")
        page.go("backup")
        page.tap("Export settings")
        page.see("with your LeetCode user name")
        self.equal(json.loads(saved(folder)[1])["leetcodeUser"], "some_one-1")
        page.go("settings")
        page.tap("Edit the LeetCode user name")
        page.run("""() => document.querySelector("#user").select()""")
        page.key("Backspace")
        page.tap("Save")
        page.see("No user name yet")
        self.equal([r for r in page.requests if not r.startswith((self.url, "blob:", "data:"))], [])
        self.equal(page.errors, [])
        context.close()

    def test_month_stays(self):
        """a tap on a day marks it, a second one shows the month; the month keeps its place and height with four, five and six weeks"""
        context, page = self.fresh(width=372)
        self.restore_sample(page)
        place = """() => { const b = document.querySelector(".cal").getBoundingClientRect(); return [scrollY, b.top, b.height].map(Math.round); }"""
        first = None
        # February 2027 has exactly four weeks, December 2026 five, May 2027 six.
        for month, rows in [("2027-02", 5), ("2026-12", 5), ("2027-05", 6)]:
            page.go("calendar/" + month)
            self.equal(page.run("""() => document.querySelectorAll(".dy").length"""), rows * 7, month)
            before = page.run(place)
            first = first or before
            self.equal(before, first, f"{month}: the same height as the others")
            page.tap(f"[data-focus='day-{month}-12']")
            page.until("""() => Boolean(document.querySelector(".dy.c")) && document.querySelector(".sh span").textContent.startsWith("12 ")""")
            self.equal(page.run(place), before, month)
            page.tap(f"[data-focus='day-{month}-12']")
            page.until("""() => !document.querySelector(".dy.c") && document.querySelector(".sh span").textContent === "Events this month" """)
            self.equal(page.run(place), before, month)
        page.go("")
        page.tap("[data-focus=card-calendar]")
        page.tap("[data-focus=day-2026-12-04]")
        page.see("Dentist")
        self.assertNotIn("Winter break", page.text())
        page.tap("Back")
        page.until(HOME, why="a day is not a step back")
        page.go("calendar")
        page.run("""() => document.querySelector(".dy.o").click()""")
        self.equal(page.run("""() => document.querySelectorAll(".dy.c, button.o").length"""), 0, "days of other months do nothing")
        context.close()

    def test_several_days(self):
        """events over several days: end, over the end of a month and a year, repeating, and moving From"""
        context, page = self.fresh()
        marked = """() => [...document.querySelectorAll("button.dy")].filter((d) => d.querySelector("svg")).map((d) => Number(d.textContent))"""
        page.go("event/new/2026-12-30")
        page.tap("#name")
        page.write("Lake")
        page.tap("[value=trip]")
        page.see("Same day")
        page.set("#end", "2026-12-29")
        page.see("The end cannot be before the start")
        page.see("Same day")
        page.set("#end", "2027-01-02")
        page.see("2 Jan 2027")
        page.tap("Save")
        page.go("calendar")
        page.see("30 Dec – 2 Jan")
        page.see("Trip, 4 days")
        self.equal(page.run(marked), [30, 31])
        page.tap("Next month")
        page.see("30 Dec – 2 Jan")
        self.equal(page.run(marked), [1, 2])
        page.tap(".ls .rw")
        page.set("#date", "2027-01-05")
        page.see("8 Jan 2027")
        page.tap("Monthly")
        page.tap("Save")
        page.until("""() => location.hash.startsWith("#/calendar/")""")
        page.see("5–8 Jan")
        page.tap("Next month")
        page.see("5–8 Feb")
        page.see("Trip, every month, 4 days")
        page.tap(".ls .rw")
        page.set("#end", "2027-02-20")
        page.tap("Save")
        page.see("28 days at most")
        page.set("#end", "")
        page.tap("Save")
        page.until("""() => location.hash.startsWith("#/calendar/")""")
        self.equal(["end" in e["content"] for e in kept(page)], [False])
        self.equal(page.errors, [])
        context.close()

    def test_type_from_event(self):
        """+ New type comes back with everything typed and the new type chosen; leaving it changes nothing"""
        context, page = self.fresh()
        form = """() => [document.querySelector("#name").value, document.querySelector("[name=type]:checked").closest("label").innerText.trim(), document.querySelector("[name=repeat]:checked").value, document.querySelector("#date").value, document.querySelector("#end").value]"""
        page.go("event/new/2026-12-16")
        page.type("#name", "Ten years")
        page.tap("Yearly")
        page.set("#end", "2026-12-18")
        page.tap("+ New type")
        page.see("New type")
        page.tap("Back")
        page.until("""() => location.hash === "#/event/new/2026-12-16" """)
        self.equal(page.run(form), ["Ten years", "Birthday", "year", "2026-12-16", "2026-12-18"])
        page.tap("+ New type")
        page.type("#name", "Anniversary")
        page.tap("[value=star]")
        page.tap("Save")
        page.until("""() => location.hash === "#/event/new/2026-12-16" """)
        self.equal(page.run(form), ["Ten years", "Anniversary", "year", "2026-12-16", "2026-12-18"])
        page.tap("Save")
        page.go("calendar")
        page.see("Anniversary, every year, 3 days")
        self.equal(page.errors, [])
        context.close()

    def test_back_everywhere(self):
        """Back from every page, by the arrow and by the browser, to the page before and the same place on it"""
        context, page = self.fresh(height=420)
        self.restore_sample(page)
        page.go("")
        page.run("""() => { history.replaceState(null, "", "#/"); }""")
        here = "() => [location.hash.replace(/^#\\/?/, ''), Math.round(scrollY)]"
        ways = [("", "[data-focus=card-leetcode]"), ("", "[data-focus=card-exercise]"), ("", "[data-focus=card-calendar]"), ("", "[data-focus=card-expenses]"), ("", "[data-focus=card-notes]"),
                ("", "[data-focus=settings]"), ("notes", "Archived notes"), ("calendar", "Add event"), ("calendar", "Event types"), ("calendar", ".ls .rw:last-child"), ("types", "New type"),
                ("types", ".ls .rw:last-child"), *(("settings", f".rw[data-focus={to}]") for to in ["widgets", "dashboard", "types", "look", "week-start", "backup"]), ("settings", "[data-focus=leetcode]")]
        for start, what in ways:
            for by in ("arrow", "browser"):
                page.go(start)
                page.run("""(w) => { [...document.querySelectorAll("a, button")].find((e) => e.matches(/^[.#[]/.test(w) ? w : "x") || e.getAttribute("aria-label") === w)?.scrollIntoView({ block: "center" }); }""", what)
                page.settled()
                before = page.run(here)
                page.tap(what)
                page.until("(h) => location.hash.replace(/^#\\/?/, '') !== h", before[0], why=what)
                page.tap("Back") if by == "arrow" else page.run("() => { history.back(); }")
                page.until("(h) => location.hash.replace(/^#\\/?/, '') === h && Boolean(document.querySelector('main'))", before[0], why=what)
                page.settled()
                after = page.run(here)
                self.assertLess(abs(after[1] - before[1]), 2, f"{start} -> {what} by {by}: {before} {after}")
        self.equal(page.errors, [])
        context.close()

    def test_build_1(self):
        """a backup and a settings file made by build 1 open, and are shown"""
        context, page = self.fresh()
        self.restore(page, self.write("one.txt", shared("samples/build-1/backup.txt")))
        page.go("backup")
        page.see("1 line could not be read")
        page.file("#import-file", self.write("one.json", shared("samples/build-1/settings.json")))
        page.see("Look: Dark") if page.run(THEME) == "light" else None
        page.until("""() => document.querySelector("dialog, .message")""")
        page.go("calendar")
        page.see("Winter break")
        page.go("notes")
        self.equal(len(note_texts(page)), 6)
        self.equal(page.errors, [])
        context.close()

    def test_back_up(self):
        """back up, and restore into an empty app: the same data"""
        context_one, one = self.fresh()
        folder = self.folder()
        context_one.downloads(folder)
        damaged = self.write("with-damage.txt", sample_backup(self.app, damaged=["a broken line"]))
        self.restore(one, damaged)
        one.go("backup")
        one.see("1 line could not be read")
        one.go("notes")
        at = one.run("""() => { const b = [...document.querySelectorAll("textarea")].find((f) => f.value === "Call the electrician").getBoundingClientRect(); return [b.left + 40, b.top + 16]; }""")
        one.tap_at(*at)
        one.tap("Change: Call the electrician")
        one.tap("Delete")
        one.see("Delete this note?")
        one.tap("Delete")
        one.until("""() => ![...document.querySelectorAll("textarea")].some((f) => f.value.includes("electrician"))""")
        one.go("backup")
        one.tap("Save a backup")
        name, text = saved(folder)
        self.equal(name, "inktop-daily-backup-2026-12-27.txt")
        context_two, two = self.fresh()
        from_one = self.write("from-one.txt", text)
        two.go("backup")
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
        page.go("backup")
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
        page.go("backup")
        page.tap("Export settings")
        text = saved(folder)[1]
        self.equal(json.loads(text), json.loads(shared("config.example.json")))
        page.go("week-start")
        page.tap("Sunday")
        page.go("backup")
        page.file("#import-file", self.write("s.json", text))
        page.see("Week starts on Monday")
        page.tap("Use")
        page.see("Settings imported.")
        page.go("week-start")
        self.equal(page.run("""() => document.querySelector("[value=monday]").checked"""), True)
        context.close()

    def test_two_pages(self):
        """two open pages: a change in one shows in the other"""
        context, page = self.fresh()
        other = context.page(self.url + "#/notes")
        page.call("Page.bringToFront")
        page.go("notes")
        add_note(page, "Seen twice")
        other.until(NOTES_ARE, 1)
        other.call("Page.bringToFront")
        other.go("event/new/2026-12-27")
        other.type("#name", "Being typed")
        page.call("Page.bringToFront")
        add_note(page, "Another")
        other.call("Page.bringToFront")
        self.equal(other.run(FIELD, "#name"), "Being typed")
        other.tap("Back")
        other.go("notes")
        other.until(NOTES_ARE, 2)
        context.close()


if __name__ == "__main__":
    unittest.main()
