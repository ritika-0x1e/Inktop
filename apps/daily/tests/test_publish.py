"""What would be published: nothing personal, nothing of the tests, and no other site is asked."""
import html
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path

from common import DAILY, HERE, Case, site

VERSION, FILES = site.make_site()
PUBLIC = ["about.html", "privacy.html", "terms.html"]
TEXTS = {name: body.decode() for name, body in FILES.items() if re.search(r"\.(html|css|js|json|webmanifest)$", name)}
GOOD = {"DAILY_ADDRESS": "https://daily.test/Inktop/", "DAILY_CONTACT": "https://daily.test/issues"}


class Publish(Case):
    def test_only_the_app(self):
        """only the app, and the version changes with any file"""
        self.equal([n for n in FILES if re.search(r"config\.json|test|BUILD-LOG|sample|\.md$|\.env", n, re.I)], [])
        self.assertTrue("shared/config.example.json" in FILES and "fonts/Inter-LICENSE.txt" in FILES and "fonts/DMSerifDisplay-LICENSE.txt" in FILES)
        self.equal([n for n in FILES if "design" in n or "look.html" in n], [], "the design is never published")
        self.assertRegex(VERSION, r"\A[0-9a-f]{10}\Z")
        self.equal(site.make_site()[0], VERSION)
        for name in FILES:
            other = site.make_site(lambda files: files.update({name: files[name] + b" "}))[0]
            self.assertNotEqual(other, VERSION, name)

    def test_folder(self):
        """the folder that is built is the same"""
        with tempfile.TemporaryDirectory(prefix="daily-site-") as target:
            subprocess.run([sys.executable, str(HERE / "site.py"), "build", target], check=True, capture_output=True,
                           env={**os.environ, "DAILY_ADDRESS": site.TRY_OUT["address"], "DAILY_CONTACT": site.TRY_OUT["contact"]})
            built = {f.relative_to(target).as_posix(): f.read_bytes() for f in Path(target).rglob("*") if f.is_file()}
        self.equal(sorted(built), sorted(FILES))
        self.assertTrue(built == FILES, "the same bytes")

    def test_no_other_site(self):
        """no other site, no inline script or style, nothing put in as HTML"""
        for name, whole in TEXTS.items():
            # A link in a public page may lead elsewhere, because it loads nothing until it is tapped.
            text = re.sub(r"<a [^>]*>[^<]*</a>", "", whole) if name in PUBLIC else whole
            sites = [m[0] for m in re.finditer(r"""(https?:)?//[a-z0-9.-]+\.[a-z]{2,}[^\s"'`)]*""", text, re.I) if m[0] != "http://www.w3.org/2000/svg"]
            self.equal(sites, [], name)
            self.assertNotRegex(text, r"innerHTML|outerHTML|insertAdjacentHTML|document\.write|\beval\(|new Function|DOMParser|srcdoc", name)
        for name in ["index.html", *PUBLIC]:
            self.assertRegex(TEXTS[name], "default-src 'none'; script-src 'self'; style-src 'self'", name)
            self.assertNotRegex(TEXTS[name], r"unsafe|<style|\sstyle=|\son[a-z]+=|<script>", name)

    def test_public_pages(self):
        """the public pages are there, and every link in them and to them works"""
        outside = ["https://developers.google.com/terms/api-services-user-data-policy", "https://myaccount.google.com/connections",
                   "https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement", "https://policies.google.com/privacy",
                   "https://www.cloudflare.com/privacypolicy/", *site.TRY_OUT.values()]
        for name in PUBLIC:
            text = TEXTS[name]
            links = [html.unescape(link) for link in re.findall(r'(?:href|src)="([^"]*)"', text)]
            for link in links:
                self.assertTrue(link in outside or ("index.html" if link == "./" else link) in FILES, f"{name}: {link}")
            for other in ["./", *(n for n in PUBLIC if n != name)]:
                self.assertIn(other, links, f"{name} links to {other}")
            self.assertIn(site.TRY_OUT["contact"], links, f"{name} has the contact")
            self.assertNotRegex(text, r"\{\{|\}\}|mailto:", name)
            for kind in json.loads(TEXTS["shared/config.example.json"])["eventTypes"]:
                self.assertNotIn(kind["name"], text, f"{name} names an event type")
        for name in ["privacy.html", "terms.html"]:
            day, shown = re.search(r'Last changed: <time datetime="([\d-]+)">([^<]+)<', TEXTS[name]).groups()
            day = date.fromisoformat(day)
            self.equal(f"{day.day} {day:%B} {day.year}", shown)
        linked = re.findall(r"\]\(([^)#]+)\)", (DAILY / "README.md").read_text("utf-8"))
        for name in PUBLIC:
            self.assertIn("phone/" + name, linked, f"README links to {name}")
        for link in linked:
            self.assertTrue(link.startswith("https:") or (DAILY / link).exists(), f"README: {link}")

    def test_build_settings(self):
        """build settings: each must be set, and not be the example's"""
        self.equal(site.check_settings(GOOD), {"address": GOOD["DAILY_ADDRESS"], "contact": GOOD["DAILY_CONTACT"]})
        self.equal(site.read_env('# note\nDAILY_ADDRESS = "https://daily.test/Inktop/"\n\nDAILY_CONTACT=https://daily.test/issues\r\n'), GOOD)
        for name in GOOD:
            with self.assertRaisesRegex(ValueError, f"{name} is missing"):
                site.check_settings({**GOOD, name: ""})
            for bad in ["daily.test", "http://daily.test/", "mailto:x@daily.test", "javascript:alert(1)", "https://me:pw@daily.test/"]:
                with self.assertRaisesRegex(ValueError, name):
                    site.check_settings({**GOOD, name: bad})
        with self.assertRaisesRegex(ValueError, "end with"):
            site.check_settings({**GOOD, "DAILY_ADDRESS": "https://daily.test/Inktop"})
        example = site.read_env((DAILY / ".env.example").read_text("utf-8"))
        self.equal(sorted(example), sorted(GOOD))
        with self.assertRaisesRegex(ValueError, "example"):
            site.check_settings(example)

    def test_greys(self):
        """without JavaScript the public pages have the same greys as the app"""
        greys = lambda css, start: re.search(r"\{([^}]*)\}", css[css.index(start):])[1].strip()
        own, app = TEXTS["pages.css"], TEXTS["old.css"]
        self.equal(greys(own, "html:not([class]) {"), greys(app, ".light {"))
        self.equal(greys(re.sub(r"^[^{]*\{", "", own[own.index("@media"):]), "html:not([class]) {"), greys(app, ".dark {"))

    def test_nothing_personal(self):
        """nothing personal"""
        example = TEXTS["shared/config.example.json"]
        for name, text in TEXTS.items():
            self.assertNotRegex(text, r"(?i)[\w.+-]+@[\w-]+\.[a-z]{2,}", name)
            self.assertNotRegex(text, r"/home/|/Users/|\b(10|192\.168|172\.(1[6-9]|2\d|3[01]))\.\d+\.\d+", name)

        # Values of a real settings file, if there is one on this computer, must not be in the build.
        def values(v):
            if isinstance(v, str):
                return [v]
            inside = v.values() if isinstance(v, dict) else v if isinstance(v, list) else []
            return [text for x in inside for text in values(x)]

        for path in [DAILY / "config.json", DAILY / "phone/config.json", DAILY / "shared/config.json"]:
            for value in values(json.loads(path.read_text("utf-8"))) if path.exists() else []:
                if len(value) < 4 or f'"{value}"' in example:
                    continue
                for name, text in TEXTS.items():
                    self.assertTrue(value not in text, f"{name} holds a value of config.json")

    def test_checksums(self):
        """the service worker's list holds every file with its checksum, and the example's look matches the sizes file"""
        listed = json.loads(re.search(r"const FILES = (\{[^}]*\});", TEXTS["sw.js"])[1])
        self.equal(listed, {n: site.sha(body) for n, body in FILES.items() if n != "sw.js"})
        greys = json.loads((DAILY / "shared/sizes.json").read_text("utf-8"))["greys"]
        css = TEXTS["old.css"]
        for look, g in greys.items():
            self.assertIn(f".{look} {{ --base: {g['base']}; --stripes: {g['stripes']}; --second: {g['secondary']}; --lines: {g['lines']}; --panel: {g['panel']}; --ink: {g['ink']};", css, look)
        for r, g, b in re.findall(r"#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})\b", css):
            self.assertTrue(r == g == b, "only greys")

    def test_workflow(self):
        """the workflow starts by hand only"""
        flow = (DAILY / "../../.github/workflows/daily-phone.yml").read_text("utf-8")
        live = "\n".join(line for line in flow.split("\n") if not re.match(r"\s*#", line))
        self.assertRegex(live, "workflow_dispatch:")
        self.assertNotRegex(live, r"\bpush:|pull_request|schedule:")
        self.assertRegex(flow, r"#.*push:")


if __name__ == "__main__":
    unittest.main()
