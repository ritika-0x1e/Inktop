"""What the tests share: the site, the browser, and the app's own functions."""

import importlib.util
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

import chrome

HERE = Path(__file__).resolve().parent
DAILY = HERE.parent


def _load_site():
    # Python's own module "site" has the same name, so ours is loaded by its path.
    spec = importlib.util.spec_from_file_location("daily_site", HERE / "site.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules["daily_site"] = module
    spec.loader.exec_module(module)
    return module


site = _load_site()


def shared(name):
    return (DAILY / "shared" / name).read_bytes().decode()


def _exact(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False)


def app_functions(browser, server):
    """A page that holds only the modules of shared/, as M.data, M.rules, M.layout and M.view, so that tests run the real code."""
    page = browser.context().page()
    page.call("Page.navigate", {"url": server.url + "fonts/Inter-LICENSE.txt"})
    page.until("""(u) => location.href.startsWith(u) && document.readyState === "complete" """, server.url)
    page.run("""async (names) => {
      window.M = {};
      for (const name of names) M[name] = await import(`/Inktop/shared/${name}.js`);
    }""", ["data", "rules", "layout", "view"])
    return page


class Case(unittest.TestCase):
    maxDiff = 3000

    def equal(self, found, wanted, why=None):
        """The same value and the same kind: 1 is not true, a missing field is not an empty one."""
        if _exact(found) != _exact(wanted):
            self.assertEqual(found, wanted, why)
            self.fail(f"{why or ''} {_exact(found)} is not {_exact(wanted)}")

    def shortDescription(self):
        return self._testMethodDoc


class BrowserCase(Case):
    """One Chrome and one site for the class. `cls.app` runs the app's own functions."""

    @classmethod
    def setUpClass(cls):
        cls.files = site.make_site()[1]
        cls.server = site.Server(lambda: cls.files).start()
        cls.addClassCleanup(cls.server.stop)
        cls.temp = Path(tempfile.mkdtemp(prefix="daily-test-files-"))
        cls.addClassCleanup(shutil.rmtree, cls.temp, ignore_errors=True)
        cls.browser = chrome.Browser()
        cls.addClassCleanup(cls.browser.close)
        cls.app = app_functions(cls.browser, cls.server)
        cls.url = cls.server.url

    def js(self, function, *args):
        return self.app.run(function, *args)

    def fresh(self, **options):
        context = self.browser.context()
        return context, context.page(self.url, **options)

    def restore(self, page, file):
        page.go("settings")
        page.file("#restore-file", file)
        page.see("In the file")
        page.tap("Restore")
        page.see("Restored.")


def add_cases(cls, cases, make):
    """One test for each case: `make(self, case)`, with the name of the case shown."""
    for i, (name, case) in enumerate(cases):
        def run(self, case=case):
            make(self, case)
        run.__doc__ = name
        setattr(cls, f"test_case_{i:02}", run)
