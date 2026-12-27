import json
import unittest
from datetime import date, timedelta

from common import BrowserCase, add_cases, shared


class Rules(BrowserCase):
    def rule(self, name, *args):
        return self.js("(name, args) => M.rules[name](...args)", name, args)

    def test_arithmetic(self):
        """calendar arithmetic agrees with a real calendar for 400 years"""
        first, last = date(1900, 1, 1), date(2300, 1, 1)
        days = (last - first).days
        found = self.js("""(day, n) => {
          const list = [];
          for (let i = 0; i < n; i++) {
            list.push(day + " " + M.rules.weekday(day));
            day = M.rules.addDays(day, 1);
          }
          return list;
        }""", "1900-01-01", days)
        self.equal(len(found), 146097)
        for i, text in enumerate(found):
            real = first + timedelta(i)
            if text != f"{real.isoformat()} {real.weekday()}":
                self.equal(text, f"{real.isoformat()} {real.weekday()}")

    def test_no_such_day(self):
        """days that do not exist are refused"""
        for d in ["2026-02-29", "2026-13-01", "2026-00-10", "2026-04-31", "2026-1-1", "", None, 20261227, "0000-01-01"]:
            self.equal(self.rule("isDate", d), False, str(d))
        for d in ["2028-02-29", "2000-02-29", "2026-12-31"]:
            self.equal(self.rule("isDate", d), True, d)

    def test_time_zones(self):
        """the day comes from the wall clock, over midnight, time zones and summer time"""
        zone = lambda name: self.app.call("Emulation.setTimezoneOverride", {"timezoneId": name})
        self.addCleanup(zone, "")

        def day(name, iso):
            zone(name)
            self.equal(self.js("() => Intl.DateTimeFormat().resolvedOptions().timeZone").replace("Calcutta", "Kolkata"), name)
            return self.js("(iso) => M.rules.localDate(new Date(iso))", iso)

        self.equal(day("Asia/Kolkata", "2026-12-27T18:29:59Z"), "2026-12-27")
        self.equal(day("Asia/Kolkata", "2026-12-27T18:30:00Z"), "2026-12-28")
        self.equal(day("Pacific/Kiritimati", "2026-12-27T10:00:00Z"), "2026-12-28")
        self.equal(day("Pacific/Pago_Pago", "2026-12-27T10:59:59Z"), "2026-12-26")
        # The clocks change on 29 March and 25 October 2026 in Berlin: 23 and 25 hours, still one day each.
        self.equal(day("Europe/Berlin", "2026-03-28T22:59:59Z"), "2026-03-28")
        self.equal(day("Europe/Berlin", "2026-03-28T23:00:00Z"), "2026-03-29")
        self.equal(day("Europe/Berlin", "2026-03-29T22:00:00Z"), "2026-03-30")
        self.equal(day("Europe/Berlin", "2026-10-25T22:59:59Z"), "2026-10-25")
        self.equal(day("Europe/Berlin", "2026-10-25T23:00:00Z"), "2026-10-26")
        for name in ["Europe/Berlin", "America/New_York", "Asia/Kolkata", "Pacific/Apia"]:
            zone(name)
            self.equal(self.rule("streak", ["2026-03-28", "2026-03-29", "2026-03-30"], [], "2026-03-30"), 3)
            self.equal(self.rule("streak", ["2026-10-24", "2026-10-25", "2026-10-26"], [], "2026-10-26"), 3)

    def test_moving(self):
        """moving notes about always gives the order asked for"""
        seed = 3

        def random(n):
            nonlocal seed
            seed = seed * 48271 % 2147483647
            return seed % n

        ids = ["a", "b", "c", "d", "e"]
        steps, wanted = [], []
        for _ in range(3000):
            id = ids[random(5)]
            to = random(5)
            steps.append([id, to])
            ids = [x for x in ids if x != id]
            ids.insert(to, id)
            wanted.append(ids)
        found = self.js("""(steps) => {
          let list = ["a", "b", "c", "d", "e"].map((id, i) => ({ id, order: (i + 1) * M.rules.ORDER_STEP }));
          return steps.map(([id, to]) => {
            const changes = M.rules.moveInOrder(list, id, to);
            list = list.map((n) => ({ ...n, ...changes.find((c) => c.id === n.id) }));
            return M.rules.inOrder(list).map((n) => n.id);
          });
        }""", steps)
        self.equal(found, wanted)


add_cases(Rules, [(c["what"], c) for c in json.loads(shared("samples/rules.json"))],
          lambda self, c: self.equal(self.rule(c["call"], *c["in"]), c["out"]))

if __name__ == "__main__":
    unittest.main()
