"""The measuring tool itself: it finds nothing where nothing differs, and every small change that was made on purpose."""
import re
import unittest

import chrome
import compare
from common import Case

SCREENS = re.findall(r'<div class="f l" id="([^"]+)-light"', compare.LOOK_FILE.read_text("utf-8"))


class Compare(Case):
    @classmethod
    def setUpClass(cls):
        cls.browser = chrome.Browser()
        cls.addClassCleanup(cls.browser.close)

    def differ(self, screen, change=None, dark=False):
        page = compare.design_page(self.browser, screen, dark)
        other = compare.design_page(self.browser, screen, dark, change)
        found = compare.report(compare.collect(page), compare.collect(other))
        page.close()
        other.close()
        return found[1], found[2]

    def test_same(self):
        """each of the 23 screens, compared with itself, light and dark: no difference"""
        self.equal(len(SCREENS), 23)
        for i, screen in enumerate(SCREENS):
            wrong, pairs = self.differ(screen, dark=bool(i % 2))
            self.equal(wrong, [], screen)
            self.assertGreater(pairs, 10, screen)

    def test_moved(self):
        """one card moved by 3 px is found, and by 2 px it is not"""
        move = """(id) => { const c = document.getElementById(id).querySelector(".card"); c.style.position = "relative"; c.style.left = "%dpx"; }"""
        wrong, _ = self.differ("17-archived-notes", move % 3)
        self.assertTrue(any(w.startswith("box div.card.ls") and "x 14 -> 17 (+3 px)" in w for w in wrong), wrong)
        self.equal(self.differ("17-archived-notes", move % 2)[0], [])

    def test_look(self):
        """any difference in font, size, weight, colour, border or corners is found, also a thing too many or missing"""
        for selector, style, word in [
            (".tb h2", "fontFamily = 'I'", "font: DM Serif Display -> Inter"), (".tb h2", "fontSize = '19.5px'", "size: 19px -> 19.5px"),
            (".nb", "fontWeight = '700'", "weight: 400 -> 700"), (".nb", "color = '#6d6d6d'", "colour:"),
            (".card", "borderColor = '#bbbbbb'", "border:"), (".card", "borderRadius = '7px'", "corners:"), (".card", "background = '#f4f4f4'", "background:"),
            (".tb svg", "strokeWidth = '1.8'", "line: 1.7px -> 1.8px"), (".rw .bu", "display = 'none'", "only in the design: box span.bu"),
            (".pg", "borderTop = '1px solid #000'", "only in the app: box div.pg"),
        ]:
            wrong, _ = self.differ("17-archived-notes", f"""(id) => {{ document.getElementById(id).querySelector("{selector}").style.{style}; }}""")
            self.assertTrue(any(word in w for w in wrong), f"{selector} {style}: {wrong}")


if __name__ == "__main__":
    unittest.main()
