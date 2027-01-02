import json
import unittest

from chrome import UNDEFINED
from common import BrowserCase, shared

EXAMPLE = json.loads(shared("config.example.json"))
WIDGETS = ["leetcode", "exercise", "reading", "calendar", "expenses", "notes", "weather"]
STEP = 1048576
SYMBOLS = json.loads(shared("symbols.json"))["symbols"]


class View(BrowserCase):
    def setUp(self):
        self.defaults = self.js("(e) => M.view.defaultEntries(e)", EXAMPLE)
        self.empty = self.view(self.defaults)

    def view(self, entries):
        return self.js("(e, s) => M.view.makeView(e, s)", entries, SYMBOLS)

    def read(self, text):
        return self.js("(t, s) => M.view.readSettings(t, s)", text, SYMBOLS)

    def changes(self, settings):
        return self.js("(s, v) => M.view.settingsChanges(s, v)", settings, self.empty)

    def test_example(self):
        """the example settings are neutral, sound, and what a new user starts with"""
        self.equal([t["name"] for t in EXAMPLE["eventTypes"]], ["Birthday", "Bill due", "Holiday", "Appointment", "Trip"])
        self.assertTrue(self.js("(list) => list.length > 0 && list.every(M.data.isEntry)", self.defaults))
        self.equal(self.js("(v) => M.view.exportSettings(v)", self.empty), EXAMPLE)
        self.equal(self.changes(self.read(json.dumps(EXAMPLE))["settings"]), [])
        self.equal(list(SYMBOLS), ["dot", "dot-empty", "triangle", "triangle-empty", "square", "square-empty", "diamond", "diamond-empty", "plus", "star"])

    def test_deleted_type(self):
        """a deleted neutral type stays deleted, defaults never win"""
        merged = self.js("(a, b) => M.data.mergeEntries(a, b)", self.defaults, [{"kind": "event-type", "id": "holiday", "time": 1, "deleted": True}])
        self.equal([t["id"] for t in self.view(merged)["types"]], ["birthday", "bill-due", "appointment", "trip"])

    def test_unusable(self):
        """entries that cannot be used are counted, not shown, and do no harm"""
        entry = lambda kind, id, content: {"kind": kind, "id": id, "time": 1, "content": content}
        view = self.view([
            *self.defaults,
            entry("note", "a", {"text": 5, "done": False, "archived": False, "order": 1}),
            entry("event", "b", {"name": "x", "type": "birthday", "date": "2026-02-30", "repeat": "never"}),
            entry("event-type", "c", {"name": "x", "symbol": "constructor", "order": 1}),
            entry("exercise", "yesterday", {"done": True}),
            entry("setting", "theme", {"value": "pink"}),
            entry("constructor", "d", {}),
            entry("from-later", "e", {}),
        ])
        self.equal(view["unreadable"], 5)
        self.equal(view["settings"]["theme"], "phone")
        self.equal(len(view["types"]), 5)

    def test_settings(self):
        """settings: import what is right, refuse what is wrong"""
        read = lambda extra: self.read(json.dumps({"format": "inktop-daily-settings", "version": 1, **extra}))
        self.equal(self.read("{")["problem"], "unknown")
        self.equal(self.read("null")["problem"], "unknown")
        self.equal(read({"version": 2})["problem"], "newer")
        kind = lambda id, name, symbol, **more: {"id": id, "name": name, "symbol": symbol, **more}
        for bad in [
            {"weekStart": "friday"}, {"theme": 1}, {"widgets": []}, {"widgets": {"games": True}}, {"widgets": {"notes": "yes"}}, {"lockScreen": {"notes": 1}}, {"leetcodeUser": "a b"}, {"leetcodeUser": ""}, {"eventTypes": {}},
            {"eventTypes": [None]}, {"eventTypes": [kind("a", " ", "dot")]}, {"eventTypes": [kind("a", "A", "heart")]},
            {"eventTypes": [kind("a", "A", "dot"), kind("a", "B", "dot")]}, {"eventTypes": [kind("a", "x" * 61, "dot")]},
        ]:
            problem = read(bad).get("problem")
            self.assertTrue(problem and problem != UNDEFINED, bad)
        settings = read({"widgets": {"leetcode": False}, "lockScreen": {"expenses": True, "notes": True}, "leetcodeUser": "some_one-1",
                         "eventTypes": [kind("class", "Class", "star"), kind("holiday", "Day off", "diamond", hideOnLock=False)]})["settings"]
        self.equal([[c["kind"], c["id"], c["content"]] for c in self.changes(settings)],
                   [["setting", "leetcode-user", {"value": "some_one-1"}], ["widget", "leetcode", {"use": False, "lock": True}], ["widget", "expenses", {"use": True, "lock": True}],
                    ["event-type", "class", {"name": "Class", "symbol": "star", "order": 6 * STEP}], ["event-type", "holiday", {"name": "Day off", "symbol": "diamond", "order": 3 * STEP}]])

    def test_lock_and_user(self):
        """widgets without `lock` are on the lock screen, except expenses and weather; the user name is in the file when there is one"""
        entry = lambda kind, id, content: {"kind": kind, "id": id, "time": 1, "content": content}
        old = self.view([entry("widget", name, {"use": True}) for name in WIDGETS])
        self.equal([name for name in WIDGETS if not old["locks"][name]], ["expenses", "weather"])
        self.equal(self.view([entry("widget", "notes", {"use": True, "lock": "no"})])["locks"], {"notes": True})
        with_name = self.view([*self.defaults, entry("setting", "leetcode-user", {"value": "some_one-1"})])
        self.equal(with_name["settings"]["leetcode-user"], "some_one-1")
        self.equal(self.js("(v) => M.view.exportSettings(v).leetcodeUser", with_name), "some_one-1")
        self.equal(self.view([entry("setting", "leetcode-user", {"value": "a b"})])["unreadable"], 1)

    def test_build_1(self):
        """a backup and a settings file of build 1 open unchanged"""
        text = shared("samples/build-1/backup.txt")
        found = self.js("(t) => M.data.readFile(t)", text)
        self.equal([found["status"], found["damaged"]], ["ok", ["a broken line"]])
        self.equal(self.js("(f) => M.data.writeFile({ writer: 'backup', time: f.header.time, entries: f.entries, damaged: f.damaged })", found), text, "written again it is the same file")
        view = self.view(self.js("(a, b) => M.data.mergeEntries(a, b)", self.defaults, found["entries"]))
        self.equal([len(view[part]) for part in ("notes", "archive", "events", "done", "resets")] + [view["unreadable"]], [6, 2, 7, 32, 1, 0])
        self.equal([t["name"] for t in view["types"]], ["Birthdays", "Bill due", "Holiday", "Appointment", "Trip", "Market"])
        self.equal(view["widgets"], {"leetcode": True, "exercise": False, "reading": True, "calendar": True, "expenses": True, "notes": True, "weather": False})
        self.equal([view["settings"]["theme"], view["settings"]["week-start"]], ["dark", "sunday"])
        settings = self.read(shared("samples/build-1/settings.json"))["settings"]
        self.equal(sorted([c["kind"], c["id"]] for c in self.changes(settings)),
                   [["event-type", "birthday"], ["event-type", "market"], ["setting", "theme"], ["setting", "week-start"], ["widget", "exercise"], ["widget", "expenses"]])


if __name__ == "__main__":
    unittest.main()
