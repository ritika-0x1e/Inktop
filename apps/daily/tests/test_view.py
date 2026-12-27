import json
import unittest

from chrome import UNDEFINED
from common import BrowserCase, shared

EXAMPLE = json.loads(shared("config.example.json"))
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
        self.equal([t["name"] for t in EXAMPLE["eventTypes"]], ["Birthday", "Bill due", "Holiday", "Appointment"])
        self.assertTrue(self.js("(list) => list.length > 0 && list.every(M.data.isEntry)", self.defaults))
        self.equal(self.js("(v) => M.view.exportSettings(v)", self.empty), EXAMPLE)
        self.equal(self.changes(self.read(json.dumps(EXAMPLE))["settings"]), [])
        self.equal(list(SYMBOLS), ["dot", "dot-empty", "triangle", "triangle-empty", "square", "square-empty", "diamond", "diamond-empty", "plus", "star"])

    def test_deleted_type(self):
        """a deleted neutral type stays deleted, defaults never win"""
        merged = self.js("(a, b) => M.data.mergeEntries(a, b)", self.defaults, [{"kind": "event-type", "id": "holiday", "time": 1, "deleted": True}])
        self.equal([t["id"] for t in self.view(merged)["types"]], ["birthday", "bill-due", "appointment"])

    def test_unusable(self):
        """entries that cannot be used are counted, not shown, and do no harm"""
        entry = lambda kind, id, content: {"kind": kind, "id": id, "time": 1, "content": content}
        view = self.view([
            *self.defaults,
            entry("note", "a", {"text": 5, "done": False, "archived": False, "order": 1}),
            entry("event", "b", {"name": "x", "type": "birthday", "date": "2026-02-30", "repeat": "never"}),
            entry("event-type", "c", {"name": "x", "symbol": "constructor", "hideOnLock": True, "order": 1}),
            entry("exercise", "yesterday", {"done": True}),
            entry("setting", "theme", {"value": "pink"}),
            entry("constructor", "d", {}),
            entry("from-later", "e", {}),
        ])
        self.equal(view["unreadable"], 5)
        self.equal(view["settings"]["theme"], "phone")
        self.equal(len(view["types"]), 4)

    def test_settings(self):
        """settings: import what is right, refuse what is wrong"""
        read = lambda extra: self.read(json.dumps({"format": "inktop-daily-settings", "version": 1, **extra}))
        self.equal(self.read("{")["problem"], "unknown")
        self.equal(self.read("null")["problem"], "unknown")
        self.equal(read({"version": 2})["problem"], "newer")
        kind = lambda id, name, symbol, **more: {"id": id, "name": name, "symbol": symbol, **more}
        for bad in [
            {"weekStart": "friday"}, {"theme": 1}, {"widgets": []}, {"widgets": {"games": True}}, {"widgets": {"notes": "yes"}}, {"eventTypes": {}},
            {"eventTypes": [None]}, {"eventTypes": [kind("a", " ", "dot")]}, {"eventTypes": [kind("a", "A", "heart")]},
            {"eventTypes": [kind("a", "A", "dot"), kind("a", "B", "dot")]}, {"eventTypes": [kind("a", "x" * 61, "dot")]},
        ]:
            problem = read(bad).get("problem")
            self.assertTrue(problem and problem != UNDEFINED, bad)
        settings = read({"widgets": {"leetcode": True}, "eventTypes": [kind("class", "Class", "star"), kind("holiday", "Day off", "diamond", hideOnLock=False)]})["settings"]
        self.equal([[c["kind"], c["id"], c["content"].get("name", c["content"].get("use")), c["content"].get("hideOnLock")] for c in self.changes(settings)],
                   [["widget", "leetcode", True, None], ["event-type", "class", "Class", True], ["event-type", "holiday", "Day off", False]])


if __name__ == "__main__":
    unittest.main()
