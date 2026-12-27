import json
import unittest

from common import BrowserCase, add_cases, shared

RULES = json.loads(shared("layout.json"))
ALL = list(RULES["widgets"])


def places(layout):
    return [[i["widget"], i["x"], i["y"], i["w"], i["h"]] for i in layout["items"]]


class Layout(BrowserCase):
    def lay(self, name, *args):
        return self.js("(name, args) => M.layout[name](...args)", name, args)

    def test_widths(self):
        """the widths are those of the design"""
        widths = {w: [int(n) for n in RULES["widgets"][w]["heights"]] for w in ALL}
        self.equal(widths, {"leetcode": [3], "exercise": [3], "reading": [6, 9, 12], "calendar": [8, 12], "expenses": [4, 12], "notes": [6, 12]})
        self.equal(RULES["columnGap"], 18)
        self.equal(RULES["sideMargin"], 56)

    def test_damaged(self):
        """a damaged layout is rejected"""
        def broken(change=None):
            layout = self.lay("startLayout", RULES)
            if change:
                change(layout)
            return self.lay("checkLayout", layout, RULES)

        def item(i, **values):
            return lambda layout: layout["items"][i].update(values)

        self.equal(broken(), None)
        for bad in [None, {}, [], "x", {"items": [], "off": []}, {"items": [None], "off": [], "weather": True}]:
            self.assertTrue(self.lay("checkLayout", bad, RULES), bad)
        self.equal(broken(item(0, widget="games")), "unknown widget")
        self.equal(broken(item(0, widget="constructor")), "unknown widget")
        self.equal(broken(lambda layout: layout["off"].append("notes")), "a widget twice")
        self.equal(broken(item(0, x=0.5)), "not a whole number")
        self.equal(broken(item(0, w=4)), "a width that is not allowed")
        self.equal(broken(item(0, h=9)), "a height that is not allowed")
        self.equal(broken(item(2, x=7)), "outside the screen")
        self.equal(broken(item(5, h=8)), "outside the screen")
        self.equal(broken(item(1, x=1)), "two widgets overlap")

    def test_stays_sound(self):
        """whatever is done to it, the layout stays sound"""
        seed = 11

        def random(n):
            nonlocal seed
            seed = seed * 48271 % 2147483647
            return seed % n

        steps = []
        for _ in range(20000):
            w = ALL[random(len(ALL))]
            steps.append([
                lambda: ["moveWidget", w, random(12), random(20)],
                lambda: ["resizeWidget", w, 1 + random(12), 1 + random(14)],
                lambda: ["turnOff", w],
                lambda: ["bringBack", w],
                lambda: ["layoutInUse", [x for x in ALL if random(4)]],
            ][random(5)]())
        checked, refused, wrong = self.js("""(steps, rules) => {
          let l = M.layout.startLayout(rules), checked = 0, refused = 0;
          const wrong = [];
          for (const [call, ...args] of steps) {
            const next = M.layout[call](l, ...args, rules);
            if (!next) { refused++; continue; }
            checked++;
            const problem = M.layout.checkLayout(next, rules);
            if (problem !== null) wrong.push([problem, next]);
            l = next;
          }
          return [checked, refused, wrong.slice(0, 3)];
        }""", steps, RULES)
        self.equal(wrong, [])
        self.equal(checked + refused, 20000)
        self.assertLess(refused, 15000)

    def test_in_use(self):
        """widgets not in use leave the layout and come back to their place"""
        start = self.lay("startLayout", RULES)
        some = self.lay("layoutInUse", start, [w for w in ALL if w not in ("leetcode", "expenses")], RULES)
        self.equal(places(some), [["exercise", 0, 0, 3, 3], ["reading", 3, 0, 9, 3], ["calendar", 0, 3, 12, 10], ["notes", 0, 13, 12, 7]])
        self.equal(some["off"], [])
        self.equal(places(self.lay("layoutInUse", some, ALL, RULES)), places(start))

    def test_columns(self):
        """the columns fall between the thick stripes, and all stays on the screen"""
        self.equal(self.lay("boxOf", {"x": 1, "y": 0, "w": 3, "h": 3}, RULES)["left"] - RULES["columnGap"] / 2, 128.5)
        for i in RULES["start"]["items"]:
            b = self.lay("boxOf", i, RULES)
            self.assertTrue(b["left"] >= 56 and b["left"] + b["width"] <= 1072 - 56 + 0.001 and b["top"] + b["height"] < 1360, b)


def sample(self, c):
    layout = self.lay("startLayout", RULES)
    for call, *args in c["steps"]:
        layout = self.lay(call, layout, *args, RULES)
    self.equal(places(layout), c["places"])
    self.equal(self.lay("checkLayout", layout, RULES), None)


add_cases(Layout, [(c["what"], c) for c in json.loads(shared("samples/layout.json"))], sample)

if __name__ == "__main__":
    unittest.main()
