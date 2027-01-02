"""Offline, updates, and storage that does not work."""
import unittest

from common import BrowserCase, site

ONE, ONE_FILES = site.make_site()

NEW_NOTE = ".paper li:last-child textarea"


def _other(files):
    files["app.css"] += b"\n:root { --version-two: 1; }\n"
    files["js/theme.js"] += b"\nwindow.versionTwo = true;\n"


# Another version: the stylesheet and a script differ.
TWO, TWO_FILES = site.make_site(_other)


class Started:
    def __init__(self, case, **options):
        self.files = ONE_FILES
        self.server = site.Server(lambda: self.files).start()
        case.addCleanup(self.server.stop)
        self.url = self.server.url
        self.context = case.browser.context()
        self.page = self.context.page(self.url, **options)


def installed(page):
    page.until("async () => Boolean((await navigator.serviceWorker.getRegistration())?.active)")


def version(page):
    return page.run("""() => [document.querySelector('meta[name="daily-version"]').content,
      getComputedStyle(document.documentElement).getPropertyValue("--version-two").trim() === "1", window.versionTwo === true]""")


class Offline(BrowserCase):
    def test_offline(self):
        """offline: opens from the start page and from any page, and keeps new notes"""
        t = Started(self)
        installed(t.page)
        t.page.close()
        t.files = None
        t.server.stop()
        page = t.context.page(t.url)
        page.see("Sunday")
        page.open(t.url + "?x#/notes")
        page.tap(NEW_NOTE)
        page.write("Written offline")
        page.tap("Back")
        page.see("Written offline")
        self.equal(page.run("""() => document.fonts.check('16px "Inter Daily"') && document.fonts.check('16px "DM Serif Daily"')"""), True, "the fonts are there too")
        t.context.close()

    def test_update(self):
        """an update changes over in one go at the next opening, never half"""
        t = Started(self)
        installed(t.page)
        t.page.close()
        page = t.context.page(t.url)
        page.go("notes")
        page.tap(NEW_NOTE)
        page.write("From the old version")
        page.tap("Back")
        page.see("From the old version")
        # Someone else's cache on the same address must stay.
        page.run("""async () => { await caches.open("another-app"); }""")
        t.files = TWO_FILES
        page.run("async () => { await (await navigator.serviceWorker.getRegistration()).update(); }")
        page.until("async () => Boolean((await navigator.serviceWorker.getRegistration()).waiting)")
        page.see("A new version is loaded")
        page.call("Page.reload")
        page.ready()
        self.equal(version(page), [ONE, False, False], "a reload with the app open stays old as a whole")
        page.close()
        page = t.context.page(t.url + "#/notes")
        self.equal(version(page), [TWO, True, True], "the next opening is new as a whole")
        page.until("""(t) => [...document.querySelectorAll("textarea")].some((f) => f.value === t)""", "From the old version")
        page.until("""async (v) => (await caches.keys()).sort().join() === "another-app,inktop-daily-files-" + v""", TWO)
        self.equal(page.errors, [])
        t.context.close()

    def test_partial_update(self):
        """a new version that arrives only in part is not taken"""
        t = Started(self)
        installed(t.page)
        t.page.close()
        # The server already has the new list, but still an old file: as it can be while a site is being published.
        t.files = {**TWO_FILES, "app.css": ONE_FILES["app.css"]}
        page = t.context.page(t.url)
        page.run("""async () => {
          const registration = await navigator.serviceWorker.getRegistration();
          await registration.update().catch(() => {});
          for (let i = 0; i < 100 && registration.installing; i++) await new Promise((r) => setTimeout(r, 20));
        }""")
        self.equal(page.run("async () => (await navigator.serviceWorker.getRegistration()).waiting"), None)
        page.close()
        page = t.context.page(t.url)
        self.equal(version(page), [ONE, False, False])
        self.equal(page.run("async () => (await caches.keys()).sort()"), ["inktop-daily-files-" + ONE])
        t.context.close()

    def test_names(self):
        """everything stored has our name in front"""
        t = Started(self)
        installed(t.page)
        t.page.go("look")
        t.page.tap("Dark")
        t.page.until("() => localStorage.length > 0")
        names = t.page.run("""async () => [
          ...Object.keys(localStorage), ...Object.keys(sessionStorage), ...(await indexedDB.databases()).map((d) => d.name), ...(await caches.keys()),
        ]""")
        self.assertGreaterEqual(len(names), 3)
        self.equal([n for n in names if not n.startswith("inktop-daily-")], [])
        t.context.close()

    def test_full(self):
        """storage full: it says so, what was typed stays, and saving works once there is room"""
        t = Started(self, before=["""() => {
          const put = IDBObjectStore.prototype.put;
          IDBObjectStore.prototype.put = function (...args) {
            if (window.full) throw new DOMException("no room", "QuotaExceededError");
            return put.apply(this, args);
          };
        }"""])
        page = t.page
        page.go("notes")
        page.run("() => { window.full = true; }")
        page.tap(NEW_NOTE)
        page.write("Do not lose this")
        page.see("storage is full")
        self.equal(page.run("""() => document.querySelector("textarea").value"""), "Do not lose this")
        page.run("() => { window.full = false; }")
        page.write("!")
        page.until("""() => !document.body.innerText.includes("storage is full")""")
        page.tap("Back")
        page.see("Do not lose this!")
        page.run("() => { window.full = true; }")
        page.go("exercise")
        page.tap("Done today")
        page.see("storage is full")
        self.equal(page.run("""() => document.querySelector("[data-focus=today]").getAttribute("aria-pressed")"""), "false")
        page.go("widgets")
        page.tap("Use Notes")
        page.see("storage is full")
        self.equal(page.until("""() => document.querySelector('[data-focus="use-notes"]')?.getAttribute("aria-checked") === "true" """), True, "the switch goes back")
        t.context.close()

    def test_blocked(self):
        """storage blocked: the app opens, says so, and keeps the form"""
        t = Started(self, before=["""() => {
          IDBFactory.prototype.open = () => { throw new DOMException("no", "SecurityError"); };
          Object.defineProperty(window, "localStorage", { get() { throw new DOMException("no", "SecurityError"); } });
        }"""])
        t.page.see("does not let Daily keep anything")
        t.page.go("notes")
        t.page.run("""() => document.querySelector("#messages").replaceChildren()""")
        t.page.tap(NEW_NOTE)
        t.page.write("Still here")
        t.page.see("does not let Daily keep anything")
        self.equal(t.page.run("""() => document.querySelector("textarea").value"""), "Still here")
        self.equal(t.page.errors, [])
        t.context.close()

    def test_newer_data(self):
        """data of a newer version is left alone"""
        t = Started(self, before=["""() => {
          if (location.search === "?newer") return;
          window.makeNewer = () => new Promise((resolve) => {
            const request = indexedDB.open("inktop-daily-data", 2);
            request.onsuccess = () => { request.result.close(); resolve(); };
          });
        }"""])
        t.page.run("() => window.makeNewer()")
        t.page.open(t.url + "?newer")
        t.page.see("from a newer version of Daily")
        self.equal(t.page.run("""() => document.querySelectorAll("a, button").length"""), 0)
        self.equal(t.page.run("""async () => (await indexedDB.databases()).find((d) => d.name === "inktop-daily-data").version"""), 2)
        t.context.close()


if __name__ == "__main__":
    unittest.main()
