"""The public pages: about, privacy, terms. Readable at phone size, without JavaScript, offline, and with nothing from another site."""
import unittest

from common import BrowserCase, add_cases, site
from look import LOOK

PAGES = {"about": "Daily", "privacy": "Privacy", "terms": "Terms"}
BASE = """() => getComputedStyle(document.documentElement).getPropertyValue("--base").trim()"""
HEADING = """() => document.querySelector("h1").innerText"""


class Public(BrowserCase):
    def test_large_text(self):
        """with a much larger text size nothing sticks out"""
        more = b"\n:root { font-size: calc(150% + (var(--wide) - 384px) / 24); }"
        big = site.make_site(lambda files: files.update({"pages.css": files["pages.css"] + more}))[1]
        server = site.Server(lambda: big).start()
        self.addCleanup(server.stop)
        context = self.browser.context()
        page = context.page()
        for name in PAGES:
            page.open(f"{server.url}{name}.html")
            self.equal(page.run(LOOK), [], name)
        context.close()

    def test_settings_and_offline(self):
        """Settings leads to each page, back returns, the chosen look stays, and all of it works offline"""
        server = site.Server(lambda: self.files).start()
        context = self.browser.context()
        page = context.page(server.url)
        page.go("settings")
        page.tap("Dark")
        page.until("""() => localStorage.getItem("inktop-daily-theme") === "dark" """)
        page.until("async () => Boolean((await navigator.serviceWorker.getRegistration())?.active)")
        page.close()
        server.stop()

        page = context.page(server.url + "#/settings")
        for label, title in [("About Daily", "Daily"), ("Privacy", "Privacy"), ("Terms", "Terms")]:
            page.tap(label)
            page.until("""(t) => location.pathname.endsWith(".html") && document.querySelector("h1")?.innerText === t""", title)
            self.equal(page.run(BASE), "#222222")
            page.run("() => { history.back(); }")
            page.until("""() => location.hash === "#/settings" && document.querySelector("h1")?.innerText === "Settings" """)
        page.tap("Terms")
        page.until("""() => location.pathname.endsWith("terms.html")""")
        page.tap("Privacy")
        page.until("""() => location.pathname.endsWith("privacy.html")""")
        page.tap("Open Daily")
        page.see("Sunday")
        self.equal(page.errors, [])
        # Offline and without JavaScript.
        page.call("Emulation.setScriptExecutionDisabled", {"value": True})
        page.open(server.url + "privacy.html")
        self.equal(page.run(HEADING), "Privacy")
        context.close()


def each_page(self, case):
    width, dark, script = case
    context = self.browser.context()
    page = context.page(width=width, dark=dark)
    if not script:
        page.call("Emulation.setScriptExecutionDisabled", {"value": True})
    for name, title in PAGES.items():
        page.open(f"{self.url}{name}.html")
        self.equal(page.run(HEADING), title)
        self.equal(page.run("() => document.documentElement.className"), ("dark" if dark else "light") if script else "")
        self.equal(page.run(BASE), "#222222" if dark else "#e6e6e6")
        self.equal(page.run(LOOK), [], name)
    self.equal(page.errors, [])
    self.assertGreater(len(page.requests), 3)
    self.equal([r for r in page.requests if not r.startswith(self.url)], [])
    context.close()


add_cases(Public, [(f"at {w}, {'dark' if d else 'light'}, {'with' if s else 'without'} JavaScript", (w, d, s))
                   for w in (360, 412) for d in (False, True) for s in (True, False)], each_page)

if __name__ == "__main__":
    unittest.main()
