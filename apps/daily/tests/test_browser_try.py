"""The page /try/ in one Chrome, its Worker in another, with its real headers. Google, Drive and LeetCode are stand-ins."""
import json
import threading
import time
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, quote, urlsplit

import chrome
from worker_case import REFRESH, SCOPE, WorkerCase

INSIDE = "https://try.test"
TOTALS = {"month": "2026-12", "currency": "INR", "budget": 30000, "monthTotal": 18450.5, "today": "2026-12-28", "todayTotal": 620}

# Drive as the page sees it. Everything else goes on to the Worker.
DRIVE = """() => {
  const real = window.fetch;
  window.standIn = { asked: [], folders: [{ id: "f1" }], files: [{ id: "t1" }], text: "", status: 200, user: { emailAddress: "made-up@daily.test" } };
  window.fetch = async (url, how) => {
    if (!String(url).startsWith("https://")) return real(url, how);
    const d = window.standIn;
    const u = new URL(url);
    d.asked.push([how.method ?? "GET", u.origin + u.pathname, u.searchParams.get("q"), how.headers.Authorization]);
    if (d.status !== 200) return new Response("made-up detail", { status: d.status });
    if (u.pathname.endsWith("/about")) return Response.json({ user: d.user });
    if (u.searchParams.get("alt") === "media") return new Response(d.text);
    return Response.json({ files: u.searchParams.get("q").includes("vnd.google-apps.folder") ? d.folders : d.files });
  };
}"""


class Bridge(BaseHTTPRequestHandler):
    """Gives each request to the Worker, which believes that it is at INSIDE. Google's page is a stand-in that says yes at once."""

    def pass_on(self):
        outside = self.server.address
        length = int(self.headers.get("Content-Length") or 0)
        more = {"body": self.rfile.read(length).decode()} if length else {}
        if self.headers.get("Origin"):
            more["origin"] = self.headers["Origin"].replace(outside, INSIDE)
        with self.server.lock:
            answer = self.server.cf.call(self.command, self.path, worker="try", host=INSIDE, **more)
        body = answer["text"].encode()
        self.send_response(answer["status"])
        for name, value in answer["headers"].items():
            if name == "location" and value.startswith("https://accounts.google.com/"):
                value = f"{outside}/auth/callback?{self.server.google}&state={quote(parse_qs(urlsplit(value).query)['state'][0])}"
            self.send_header(name, value.replace(INSIDE, outside))
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    do_GET = do_POST = pass_on

    def log_message(self, *args):
        pass


class Try(WorkerCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Bridge)
        cls.server.daemon_threads = True
        cls.server.address = f"http://127.0.0.1:{cls.server.server_address[1]}"
        cls.server.cf, cls.server.lock = cls.cf, threading.Lock()
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(cls.server.shutdown)
        cls.browser = chrome.Browser()
        cls.addClassCleanup(cls.browser.close)

    def setUp(self):
        self.cf.reset(APP_URL=INSIDE + "/try/")
        self.server.google = "code=google-code"
        self.page = self.browser.context().page(self.server.address + "/try/", before=[DRIVE])

    def worker(self, name, value):
        with self.server.lock:
            self.cf.set(name, value)

    def shown(self, where, text):
        return self.page.until("(s, t) => { const x = document.querySelector(s).innerText; return x.includes(t) && x; }", where, text)

    def connect(self):
        self.page.tap("Sign in with Google")
        self.shown("#google", "address: ")

    def look(self, last="Fields sound: ", **drive):
        self.page.run("(d) => Object.assign(window.standIn, { asked: [] }, d)", drive)
        self.page.run("() => { document.querySelector('#file').textContent = ''; }")
        self.page.tap("Look for the totals file")
        return self.shown("#file", last).split("\n")

    def test_whole_way(self):
        """sign in, look, disconnect, look again"""
        self.equal(self.look("connected"), ["not connected"])
        self.connect()
        self.equal(self.shown("#google", "address"), "Connected.\nDrive tells the account's address: yes")
        self.equal(self.page.run("() => location.hash"), "", "the code is out of the address")
        self.equal(self.page.run("() => Object.keys(localStorage).sort()"), ["inktop-daily-try-key", "inktop-daily-try-since"])
        yes = ["Folder found: yes", "File found: yes", "File readable: yes", "Fields sound: yes"]
        self.equal(self.look(text=json.dumps(TOTALS)), yes)
        asked = self.page.run("() => window.standIn.asked")
        self.equal({(a[0], a[3]) for a in asked} == {("GET", "Bearer made-up-hour-token")}, True, "only read")
        self.assertIn("'f1' in parents", asked[1][2])
        for secret in ["18450", "620", "30000", "made-up"]:
            self.assertNotIn(secret, self.page.text())
        self.page.tap("Disconnect")
        self.shown("#end", "Disconnected.")
        self.equal(self.look("connected"), ["not connected"])
        self.equal(self.page.run("() => localStorage.length"), 0)
        self.equal(self.cf.get("entries"), {})
        self.equal([a["url"] for a in self.cf.get("asked") if "revoke" in a["url"]], [])
        self.assertTrue(all(u.startswith(self.server.address) for u in self.page.requests), self.page.requests)
        self.equal(self.page.errors, [])

    def test_files(self):
        """what is missing or broken is told apart, without a number"""
        self.connect()
        self.equal(self.look(folders=[]), ["Folder found: no", "File found: no", "File readable: no", "Fields sound: no"])
        self.equal(self.look(folders=[{"id": "f1"}, {"id": "f2"}], files=[])[:2], ["Folder found: yes", "File found: no"])
        self.assertIn("('f1' in parents or 'f2' in parents)", self.page.run("() => window.standIn.asked[1][2]"))
        bad = ["", "{", "null", "[]"] + [json.dumps({**TOTALS, **b}) for b in [{"monthTotal": "18450"}, {"todayTotal": None}, {"month": "2026-13"}, {"today": 5}, {"currency": "<b>"}, {"budget": "x"}]]
        for text in bad:
            self.equal(self.look(files=[{"id": "t1"}], text=text)[2:], ["File readable: yes", "Fields sound: no"], text)
        self.equal(self.look(text=json.dumps({**TOTALS, "budget": None, "version": 2}))[3], "Fields sound: yes")
        self.equal(self.look("HTTP", status=403)[-1], "Drive answered with HTTP 403.")

    def test_sign_in_fails(self):
        """not allowed, not ticked, and somebody else's link"""
        self.server.google = "error=access_denied"
        self.page.tap("Sign in with Google")
        self.shown("#google", "access was not allowed")
        self.server.google = "code=b"
        self.worker("google", {"token": REFRESH, "scope": "openid"})
        self.page.tap("Sign in with Google")
        self.shown("#google", "not ticked")
        self.worker("google", {"token": REFRESH, "scope": SCOPE})
        # Somebody else began this one: their code arrives here, where another verifier waits.
        with self.server.lock:
            self.cf.page.run("""async () => {
              const t = await W.call("try", "GET", "https://try.test/auth/start?challenge=" + "0".repeat(64));
              const s = new URL(t.headers.location).searchParams.get("state");
              W.link = (await W.call("try", "GET", "https://try.test/auth/callback?code=theirs&state=" + s)).headers.location;
            }""")
        self.page.run("(h) => { location.hash = h; }", urlsplit(self.cf.get("link")).fragment)
        self.shown("#google", "not started on this phone")
        self.equal(self.page.run("() => localStorage.getItem('inktop-daily-try-key')"), None)
        self.page.run("() => { location.hash = 'daily-error=<b>constructor'; }")
        self.shown("#google", "It failed.")

    def test_store_is_slow(self):
        """a code that the store does not know yet is tried again"""
        with self.server.lock:
            self.cf.page.run("() => { const real = W.store.get; let n = 0; W.store.get = async (k) => (k.startsWith('code:') && n++ < 1 ? null : real(k)); W.undo = () => { W.store.get = real; }; }")
        try:
            self.connect()
        finally:
            with self.server.lock:
                self.cf.page.run("() => W.undo()")

    def test_connection_gone(self):
        """a permission that is gone says so and forgets the key"""
        self.connect()
        self.worker("google", {"says": [{"error": "invalid_grant"}, 400]})
        self.equal(self.look("gone"), ["not connected", "Google says that the permission is gone. Sign in again."])
        self.equal(self.look("connected"), ["not connected"])

    def test_leetcode(self):
        """LeetCode: answered or refused, status, size and number, nothing else"""
        today = json.dumps({"data": {"activeDailyCodingChallengeQuestion": {"question": {"questionFrontendId": "<i>9001</i>", "title": "Made up"}}}})
        user = json.dumps({"data": {"matchedUser": {"submitStatsGlobal": {"acSubmissionNum": []}, "userCalendar": None}}})
        self.worker("leetcode", {"today": today, "user": user})
        self.page.tap("Ask LeetCode")
        self.equal(self.shown("#leetcode", "HTTP"), f"Today's question: answered, HTTP 200, {len(today)} bytes, number <i>9001</i>")
        self.page.type("#user", "made_up")
        self.page.tap("Ask LeetCode")
        self.equal(self.shown("#leetcode", "Calendar").split("\n")[1:], [f"Solved counts: answered, HTTP 200, {len(user)} bytes", f"Calendar: refused, HTTP 200, {len(user)} bytes"])
        self.worker("leetcode", {"today": "<html>", "user": "<html>", "status": 403})
        self.page.tap("Ask LeetCode")
        self.equal(self.shown("#leetcode", "403").split("\n"), [f"{n}: refused, HTTP 403, 6 bytes" for n in ["Today's question", "Solved counts", "Calendar"]])

    def test_before_the_address_is_set(self):
        """the page says which setting is wrong"""
        for app, text in [("https://name.example/try/", "is not this page's address"), ("", "setting of the Worker is missing")]:
            with self.server.lock:
                self.cf.reset(APP_URL=app)
            self.page.tap("Ask LeetCode")
            self.shown("#leetcode", text)

    def test_policy(self):
        """a strict policy, new for each visit, and it holds; nothing is wider than the phone"""
        self.equal(self.page.run("() => document.documentElement.scrollWidth <= innerWidth"), True)
        with self.server.lock:
            one, two = [self.cf.call("GET", "/try/", worker="try", host=INSIDE)["headers"]["content-security-policy"] for _ in range(2)]
        self.assertNotEqual(one, two)
        self.assertTrue(one.startswith("default-src 'none'; script-src 'nonce-"))
        self.assertIn("connect-src 'self' https://www.googleapis.com;", one)
        self.assertNotIn("unsafe", one)
        self.page.run("() => { const s = document.createElement('script'); s.textContent = 'window.bad = 1'; document.body.append(s); }")
        self.equal(self.page.run("() => window.bad === undefined"), True)


if __name__ == "__main__":
    unittest.main()
