"""Drives a Chrome that is already on the computer, over its DevTools connection. Needs nothing but Python.

What runs inside a page is JavaScript, given as text: a function, called with the values that follow it.
"""

import base64
import fcntl
import json
import os
import select
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PLACES = [os.environ.get("CHROME"), "/usr/bin/google-chrome", "/usr/bin/chromium", "/usr/bin/chromium-browser", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"]
NOW = "2026-12-27T12:03:00"
KEYS = {"Enter": 13, "Backspace": 8, "Escape": 27, "ArrowUp": 38, "ArrowDown": 40, "ArrowLeft": 37, "ArrowRight": 39, "Home": 36, "End": 35}
UNDEFINED = "\0undefined"

# JSON drops these or turns them into null. The tests must see the difference.
PACK = r"""(v) => JSON.stringify(v, (k, x) => x === undefined ? "\0undefined" : Object.is(x, -0) ? "\0-0" : typeof x === "number" && !Number.isFinite(x) ? "\0" + x : x)"""

# A clock the test can set. It keeps running from there.
CLOCK = """(iso) => {
  const Real = Date;
  let shift = new Real(iso).getTime() - Real.now();
  window.setClock = (to) => (shift = new Real(to).getTime() - Real.now());
  window.Date = class extends Real {
    constructor(...args) {
      super(...(args.length ? args : [Real.now() + shift]));
    }
    static now() {
      return Real.now() + shift;
    }
  };
}"""

# The middle of what a person would tap: a selector, or the text or label of something that can be tapped.
MIDDLE = r"""(w) => {
  const seen = (e) => e.getClientRects().length > 0;
  let e = null;
  if (/^[.#[]/.test(w)) e = [...document.querySelectorAll(w)].find(seen);
  else {
    const top = document.querySelector("dialog[open]") ?? document;
    const all = [...top.querySelectorAll("button, a, label, [role=switch]")].filter(seen);
    const name = (x) => (x.getAttribute("aria-label") ?? x.innerText).trim().replace(/\s+/g, " ");
    e = all.find((x) => name(x) === w) ?? all.find((x) => name(x).startsWith(w));
  }
  if (!e || e.disabled) return null;
  const inView = (b) => b.top >= 0 && b.bottom <= innerHeight - 60;
  if (!inView(e.getBoundingClientRect()) && !e.closest(".bottom-bar, dialog, #messages")) e.scrollIntoView({ block: "center" });
  const b = e.getBoundingClientRect();
  return { x: b.left + b.width / 2, y: b.top + b.height / 2 };
}"""


class ChromeError(Exception):
    pass


def call_text(function, args):
    # Through JSON.parse, so that a name such as __proto__ stays an ordinary name.
    values = json.dumps(json.dumps(args))
    return f"({function})(...JSON.parse({values}))"


def says_yes(value):
    """What JavaScript counts as true: an empty list does, an empty text does not."""
    return not (value is None or value is False or value == "" or value == UNDEFINED or (type(value) in (int, float) and value == 0))


class Browser:
    def __init__(self):
        program = next((p for p in PLACES if p and Path(p).exists()), None)
        if not program:
            raise ChromeError("No Chrome found. Set CHROME to its path.")
        self.profile = tempfile.mkdtemp(prefix="daily-test-")
        # Chrome reads commands from its file 3 and answers on 4. A tiny start program puts the pipes there.
        high = lambda fd: (fcntl.fcntl(fd, fcntl.F_DUPFD_CLOEXEC, 20), os.close(fd))[0]
        (commands, self.write), (self.read, answers) = [[high(fd) for fd in os.pipe()] for _ in range(2)]
        start = "import os, sys; os.dup2(int(sys.argv[1]), 3); os.dup2(int(sys.argv[2]), 4); os.execv(sys.argv[3], sys.argv[3:])"
        self.process = subprocess.Popen(
            [sys.executable, "-I", "-c", start, str(commands), str(answers), program, "--headless=new", "--remote-debugging-pipe", f"--user-data-dir={self.profile}",
             "--no-first-run", "--no-default-browser-check", "--disable-background-networking", "--disable-component-update", "--disable-sync", "--hide-scrollbars",
             # Smoothing in greys, as on phones. In colours, the same letters would differ from one page to the next.
             "--disable-lcd-text", "about:blank"],
            pass_fds=(commands, answers), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.close(commands)
        os.close(answers)
        self.last = 0
        self.buffer = bytearray()
        self.listeners = {}

    def _next(self, end):
        """The next message, or an error when `end` passes."""
        searched = 0
        while True:
            at = self.buffer.find(b"\0", searched)
            if at >= 0:
                message = json.loads(self.buffer[:at])
                del self.buffer[:at + 1]
                return message
            searched = len(self.buffer)
            if not select.select([self.read], [], [], max(0, end - time.monotonic()))[0]:
                raise ChromeError("Chrome does not answer")
            data = os.read(self.read, 1 << 20)
            if not data:
                raise ChromeError("Chrome has stopped")
            self.buffer += data

    def send(self, method, params=None, session=None):
        self.last += 1
        number = self.last
        message = {"id": number, "method": method, "params": params or {}}
        if session:
            message["sessionId"] = session
        data = memoryview(json.dumps(message).encode() + b"\0")
        while data:
            data = data[os.write(self.write, data):]
        end = time.monotonic() + 60
        while True:
            answer = self._next(end)
            if "method" in answer:
                listener = self.listeners.get(answer.get("sessionId"))
                if listener:
                    listener(answer["method"], answer["params"])
            elif answer.get("id") == number:
                if "error" in answer:
                    raise ChromeError(f"{method}: {answer['error']['message']}")
                return answer["result"]

    def context(self):
        """A browser of its own: its own storage and service workers."""
        return Context(self)

    def close(self):
        try:
            self.send("Browser.close")
        except (ChromeError, OSError):
            pass
        try:
            self.process.wait(10)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
        os.close(self.write)
        os.close(self.read)
        for _ in range(10):
            shutil.rmtree(self.profile, ignore_errors=True)
            if not os.path.exists(self.profile):
                break
            time.sleep(0.1)


class Context:
    def __init__(self, browser):
        self.browser = browser
        self.id = browser.send("Target.createBrowserContext")["browserContextId"]

    def page(self, url=None, **options):
        return Page(self, url, **options)

    def close(self):
        self.browser.send("Target.disposeBrowserContext", {"browserContextId": self.id})

    def downloads(self, folder):
        self.browser.send("Browser.setDownloadBehavior", {"behavior": "allow", "browserContextId": self.id, "downloadPath": str(folder)})


class Page:
    def __init__(self, context, url=None, width=360, height=780, dark=False, now=NOW, before=()):
        self.browser, self.width, self.height = context.browser, width, height
        self.errors, self.requests = [], []
        self.target = self.browser.send("Target.createTarget", {"url": "about:blank", "browserContextId": context.id})["targetId"]
        self.session = self.browser.send("Target.attachToTarget", {"targetId": self.target, "flatten": True})["sessionId"]
        self.browser.listeners[self.session] = self._heard
        for part in ["Page", "Runtime", "Log", "Network"]:
            self.call(part + ".enable")
        self._size(height)
        self.call("Emulation.setTouchEmulationEnabled", {"enabled": True})
        self.call("Emulation.setEmulatedMedia", {"features": [{"name": "prefers-color-scheme", "value": "dark" if dark else "light"}]})
        for source in [call_text(CLOCK, [now]), *(call_text(f, []) for f in before)]:
            self.call("Page.addScriptToEvaluateOnNewDocument", {"source": source})
        if url:
            self.open(url)

    def _heard(self, method, p):
        if method == "Runtime.exceptionThrown":
            details = p["exceptionDetails"]
            self.errors.append(details.get("exception", {}).get("description") or details["text"])
        if method == "Log.entryAdded" and p["entry"]["level"] == "error":
            self.errors.append(p["entry"]["text"])
        if method == "Network.requestWillBeSent":
            self.requests.append(p["request"]["url"])

    def _size(self, height):
        self.call("Emulation.setDeviceMetricsOverride", {"width": self.width, "height": height, "deviceScaleFactor": 2, "mobile": True})

    def call(self, method, params=None):
        return self.browser.send(method, params, self.session)

    def run(self, function, *args):
        expression = f"(() => {{ const pack = {PACK}; const v = {call_text(function, args)}; return v instanceof Promise ? v.then(pack) : pack(v); }})()"
        answer = self.call("Runtime.evaluate", {"expression": expression, "awaitPromise": True, "returnByValue": True})
        if "exceptionDetails" in answer:
            details = answer["exceptionDetails"]
            raise ChromeError(details.get("exception", {}).get("description") or details["text"])
        return json.loads(answer["result"]["value"])

    def until(self, function, *args, why=""):
        end = time.monotonic() + 8
        while True:
            try:
                value = self.run(function, *args)
            except ChromeError:
                value = None
            if says_yes(value):
                return value
            if time.monotonic() > end:
                try:
                    shown = self.run("() => location.hash + ' ' + document.body.innerText")
                except ChromeError:
                    shown = "?"
                raise AssertionError("\n".join([f"Waited in vain for {function} {json.dumps(args)} {why}", "Page: " + shown, *self.errors]))
            time.sleep(0.02)

    def ready(self):
        self.until("""() => document.querySelector("main") && document.fonts.status === "loaded" && true""")

    def open(self, to):
        self.call("Page.navigate", {"url": to})
        self.until("""(u) => location.href.startsWith(u) && document.readyState === "complete" """, to)
        self.ready()

    def go(self, route):
        self.run("""(r) => { location.hash = "#/" + r; }""", route)
        self.until("""(r) => location.hash === "#/" + r && document.querySelector("main") && true""", route)
        self.settled()

    def settled(self):
        self.run("() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(() => r(true))))")

    def _touch(self, kind, *at):
        self.call("Input.dispatchTouchEvent", {"type": kind, "touchPoints": [{"x": at[0], "y": at[1]}] if at else []})

    def tap(self, what):
        at = self.until(MIDDLE, what)
        self._touch("touchStart", at["x"], at["y"])
        self._touch("touchEnd")
        try:
            self.settled()
            self.settled()
        except ChromeError as error:
            # A link to another page: the old one is gone before it can answer.
            if "navigated" not in str(error):
                raise

    def drag(self, what, dx, dy, hold=0, look=None):
        """Drags with a finger; `hold` waits first, in seconds, `look` runs before it is lifted."""
        at = self.until(MIDDLE, what)
        self._touch("touchStart", at["x"], at["y"])
        time.sleep(hold)
        for i in range(1, 9):
            self._touch("touchMove", at["x"] + dx * i / 8, at["y"] + dy * i / 8)
            self.settled()
        if look:
            look()
        self._touch("touchEnd")
        self.settled()
        self.settled()

    def type(self, selector, text):
        self.until("(s) => Boolean(document.querySelector(s))", selector)
        self.run("(s) => { const e = document.querySelector(s); e.focus(); e.select?.(); }", selector)
        self.call("Input.insertText", {"text": text})

    def tap_at(self, x, y):
        self._touch("touchStart", x, y)
        self._touch("touchEnd")
        self.settled()
        self.settled()

    def write(self, text):
        """Types into what has the cursor, one character after the other, as a phone's keyboard sends them."""
        for letter in text:
            self.call("Input.insertText", {"text": letter})

    def set(self, selector, value):
        self.run("""(s, v) => {
          const e = document.querySelector(s);
          e.value = v;
          for (const n of ["input", "change"]) e.dispatchEvent(new Event(n, { bubbles: true }));
        }""", selector, value)

    def key(self, key, shift=False):
        more = {"windowsVirtualKeyCode": KEYS[key]} if key in KEYS else {}
        for kind in ["keyDown", "keyUp"]:
            text = {"text": "\r"} if key == "Enter" and kind == "keyDown" else {}
            self.call("Input.dispatchKeyEvent", {"type": kind, "key": key, "code": key, "modifiers": 8 if shift else 0, **more, **text})
        self.settled()
        self.settled()

    def file(self, selector, path):
        root = self.call("DOM.getDocument")["root"]
        found = self.call("DOM.querySelector", {"nodeId": root["nodeId"], "selector": selector})
        self.call("DOM.setFileInputFiles", {"nodeId": found["nodeId"], "files": [str(path)]})

    def text(self):
        return self.run("() => document.body.innerText")

    def see(self, text):
        return self.until("(t) => document.body.innerText.includes(t)", text)

    def picture(self):
        return base64.b64decode(self.call("Page.captureScreenshot", {"format": "png"})["data"])

    def shot(self, file, full=True):
        tall = max(self.height, -int(-self.call("Page.getLayoutMetrics")["cssContentSize"]["height"] // 1))
        # The window grows to the whole page, so that the bar at the bottom stands at its end.
        grow = full and tall > self.height
        if grow:
            self._size(tall)
        self.settled()
        Path(file).write_bytes(self.picture())
        if grow:
            self._size(self.height)

    def close(self):
        self.browser.send("Target.closeTarget", {"targetId": self.target})
        del self.browser.listeners[self.session]
