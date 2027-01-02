"""The real Worker code in Chrome, with stand-ins for its store, for Google and for LeetCode. Nothing leaves the computer."""
import hashlib
import json

import chrome
from common import DAILY, Case, site

HOST = "https://worker.test"
APP = "https://daily.test/Inktop/"
SCOPE = "https://www.googleapis.com/auth/drive.file"
REFRESH = "made-up-long-lived-token"
STORE_KEY = "bWFkZS11cC1rZXktbWFkZS11cC1rZXktbWFkZS11cC0="
SETTINGS = {"APP_URL": APP, "GOOGLE_CLIENT_ID": "made-up-client", "GOOGLE_CLIENT_SECRET": "made-up-secret", "STORE_KEY": STORE_KEY}
VERIFIER = "ab" * 32
CHALLENGE = hashlib.sha256(VERIFIER.encode()).hexdigest()

SET_UP = r"""async () => {
  const workers = { index: (await import("/Inktop/index.js")).default, try: (await import("/Inktop/try.js")).default };
  window.W = {
    reset(settings) {
      Object.assign(W, { settings, entries: {}, writes: [], deletes: [], reads: 0, asked: [], used: {}, google: {}, leetcode: {}, answers: [], logged: [], seen: {}, limit: null, broken: false });
    },
    store: {
      async get(k) {
        W.reads++;
        const e = W.entries[k];
        return e && e.until > Date.now() ? e.text : null;
      },
      async put(k, text, { expirationTtl }) {
        if (W.broken) throw new Error("the day's writes are used up");
        W.writes.push([k, expirationTtl]);
        W.entries[k] = { text, until: Date.now() + expirationTtl * 1000 };
      },
      async delete(k) {
        W.deletes.push(k);
        delete W.entries[k];
      },
    },
    async call(name, method, url, { origin, body, ip } = {}) {
      const headers = new Headers({ "CF-Connecting-IP": ip ?? "192.0.2.1" });
      if (origin) headers.set("Origin", origin);
      const env = { ...W.settings, STORE: W.store };
      if (W.limit !== null) {
        env.LIMIT = { limit: async ({ key }) => ({ success: (W.seen[key] = (W.seen[key] ?? 0) + 1) <= W.limit }) };
      }
      const answer = await workers[name].fetch({ method, url, headers, body: body === undefined ? null : new Response(body).body }, env);
      const found = { status: answer.status, headers: Object.fromEntries(answer.headers), text: await answer.text() };
      W.answers.push(JSON.stringify(found));
      return found;
    },
  };
  for (const n of ["log", "info", "warn", "error", "debug"]) console[n] = (...a) => W.logged.push(a.join(" "));
  const json = (value, status = 200) => new Response(JSON.stringify(value), { status });
  window.fetch = async (url, how) => {
    W.asked.push({ url: String(url), body: String(how.body) });
    if (url === "https://oauth2.googleapis.com/token") {
      if (W.google.down) throw new TypeError("no network");
      if (W.google.says) return json(...W.google.says);
      const q = new URLSearchParams(how.body);
      if (q.get("grant_type") === "refresh_token") return json({ access_token: "made-up-hour-token", expires_in: 3599, scope: "x", token_type: "Bearer" });
      // As Google does: a code works once.
      if (W.used[q.get("code")]) return json({ error: "invalid_grant", error_description: "made-up detail" }, 400);
      W.used[q.get("code")] = true;
      return json({ access_token: "made-up-hour-token", expires_in: 3599, refresh_token: W.google.token, scope: W.google.scope, token_type: "Bearer" });
    }
    if (url === "https://leetcode.com/graphql/") {
      if (W.leetcode.down) throw new TypeError("no network");
      const { query } = JSON.parse(how.body);
      return new Response(W.leetcode[query.includes("matchedUser") ? "user" : "today"], { status: W.leetcode.status ?? 200 });
    }
    throw new Error("A stand-in is missing for " + url);
  };
}"""


class Runtime:
    """A Chrome of its own that stands for Cloudflare."""

    def __init__(self):
        files = {name: (DAILY / "worker" / name).read_bytes() for name in ["index.js", "try.js"]}
        files["index.html"] = b"<!DOCTYPE html><link rel=icon href=data:,><main></main>"
        self.server = site.Server(lambda: files).start()
        self.browser = chrome.Browser()
        self.page = self.browser.context().page(self.server.url)
        self.page.run(SET_UP)

    def close(self):
        self.browser.close()
        self.server.stop()

    def reset(self, **settings):
        self.page.run("(s) => { W.reset(s); }", {**SETTINGS, **settings})
        self.set("google", {"token": REFRESH, "scope": SCOPE})
        self.page.run("(iso) => setClock(iso)", chrome.NOW)

    def set(self, name, value):
        self.page.run("(n, v) => { W[n] = v; }", name, value)

    def get(self, name):
        return self.page.run("(n) => W[n]", name)

    def later(self, seconds):
        self.page.run("(s) => setClock(new Date(Date.now() + s * 1000).toISOString())", seconds)

    def call(self, method, path, worker="index", host=HOST, **more):
        return self.page.run("(...a) => W.call(...a)", worker, method, host + path, more)


class WorkerCase(Case):
    @classmethod
    def setUpClass(cls):
        cls.cf = Runtime()
        cls.addClassCleanup(cls.cf.close)

    def setUp(self):
        self.cf.reset()

    def post(self, path, value, origin="https://daily.test", **more):
        body = value if isinstance(value, str) else json.dumps(value)
        answer = self.cf.call("POST", path, origin=origin, body=body, **more)
        return answer["status"], json.loads(answer["text"])
