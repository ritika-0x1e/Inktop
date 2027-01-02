"""The sign-in Worker: every way in, and what must not get through."""
import json
import re
import unittest
from urllib.parse import parse_qsl, quote, urlsplit

from common import DAILY
from worker_case import APP, CHALLENGE, HOST, REFRESH, SCOPE, SETTINGS, STORE_KEY, VERIFIER, WorkerCase

DAY = 86400


class Worker(WorkerCase):
    def start(self, challenge=CHALLENGE):
        answer = self.cf.call("GET", "/auth/start?challenge=" + challenge)
        self.equal(answer["status"], 302)
        return answer["headers"]["location"]

    def state(self):
        return dict(parse_qsl(urlsplit(self.start()).query))["state"]

    def back(self, state, more="&code=google-code"):
        answer = self.cf.call("GET", f"/auth/callback?state={quote(state)}{more}")
        self.equal(answer["status"], 302)
        where = answer["headers"]["location"]
        self.assertTrue(where.startswith(APP + "#daily-"), where)
        return where[len(APP) + 1:]

    def code(self):
        name, value = self.back(self.state()).split("=")
        self.equal(name, "daily-code")
        return value

    def sign_in(self):
        status, answer = self.post("/auth/finish", {"code": self.code(), "verifier": VERIFIER})
        self.equal(status, 200)
        return answer["key"]

    def places(self):
        return sorted(k.split(":")[0] for k in self.cf.get("entries"))

    def test_whole_sign_in(self):
        """a whole sign-in, a token, and the end"""
        where = urlsplit(self.start())
        self.equal(where.scheme + "://" + where.netloc + where.path, "https://accounts.google.com/o/oauth2/v2/auth")
        asked = dict(parse_qsl(where.query))
        state = asked.pop("state")
        self.equal(asked, {"client_id": "made-up-client", "redirect_uri": HOST + "/auth/callback", "response_type": "code", "scope": SCOPE, "access_type": "offline", "prompt": "consent"})
        self.assertNotIn(CHALLENGE, state)
        code = self.back(state).removeprefix("daily-code=")
        self.assertRegex(code, r"\A[0-9a-f]{64}\Z")
        status, answer = self.post("/auth/finish", {"code": code, "verifier": VERIFIER})
        self.equal((status, list(answer)), (200, ["key"]))
        self.assertRegex(answer["key"], r"\A[0-9a-f]{64}\Z")
        self.equal(self.post("/token", {"key": answer["key"]}), (200, {"access_token": "made-up-hour-token", "expires_in": 3599}))
        self.equal(self.places(), ["phone"])
        self.equal(self.post("/disconnect", {"key": answer["key"]}), (200, {"ok": True}))
        self.equal(self.cf.get("entries"), {})
        self.equal(self.post("/token", {"key": answer["key"]}), (401, {"error": "unknown"}))

    def test_writes(self):
        """three writes for a sign-in, none for 1,000 starts, then one in 30 days"""
        self.cf.page.run("async (u) => { for (let i = 0; i < 1000; i++) await W.call('index', 'GET', u); }", HOST + "/auth/start?challenge=" + CHALLENGE)
        self.equal([self.cf.get(n) for n in ["writes", "deletes", "reads"]], [[], [], 0])
        self.cf.set("answers", [])
        key = self.sign_in()
        self.equal([(k.split(":")[0], ttl) for k, ttl in self.cf.get("writes")], [("code", 300), ("phone", 183 * DAY)])
        self.equal(len(self.cf.get("deletes")), 1)
        for _ in range(3):
            self.equal(self.post("/token", {"key": key})[0], 200)
        self.cf.later(29 * DAY)
        self.post("/token", {"key": key})
        self.equal(len(self.cf.get("writes")), 2)
        self.cf.later(2 * DAY)
        self.cf.set("broken", True)
        self.equal(self.post("/token", {"key": key})[0], 200, "a full store does not stop the token")
        self.cf.set("broken", False)
        for _ in range(3):
            self.post("/token", {"key": key})
        self.equal(len(self.cf.get("writes")), 3)
        self.cf.later(182 * DAY)
        self.equal(self.post("/token", {"key": key})[0], 200, "used, so it goes on")
        self.cf.later(184 * DAY)
        self.equal(self.post("/token", {"key": key}), (401, {"error": "unknown"}), "unused for 6 months")

    def test_state(self):
        """a wrong, old, changed or used state"""
        good = self.state()
        changed = good[:30] + ("A" if good[30] != "A" else "B") + good[31:]
        for bad in ["", "x", "%%%", changed, good[:-4], good + "AAAA", "A" * 200]:
            self.equal(self.back(bad), "daily-error=expired", bad)
        self.equal(self.cf.get("asked"), [], "Google is not asked")
        self.cf.reset(STORE_KEY="YW5vdGhlci1rZXktYW5vdGhlci1rZXktYW5vdGhlci0=")
        self.equal(self.back(good), "daily-error=expired", "sealed with another key")
        self.cf.reset()
        old = self.state()
        self.cf.later(601)
        self.equal(self.back(old), "daily-error=expired")
        used = self.state()
        self.assertTrue(self.back(used).startswith("daily-code="))
        self.equal(self.back(used), "daily-error=google", "Google's code works once")
        self.equal(len(self.cf.get("writes")), 1)

    def test_verifier_and_code(self):
        """a wrong verifier, a code used twice, an old code"""
        code = self.code()
        self.equal(self.post("/auth/finish", {"code": code, "verifier": "cd" * 32}), (403, {"error": "verifier"}))
        self.equal(self.places(), ["code"])
        self.equal(self.post("/auth/finish", {"code": code, "verifier": VERIFIER})[0], 200)
        self.equal(self.post("/auth/finish", {"code": code, "verifier": VERIFIER}), (401, {"error": "unknown"}))
        self.equal(self.places(), ["phone"])
        old = self.back(self.state(), "&code=another").removeprefix("daily-code=")
        self.cf.later(301)
        # Also when the store still has it.
        self.cf.page.run("() => { for (const e of Object.values(W.entries)) e.until += 1e9; }")
        self.equal(self.post("/auth/finish", {"code": old, "verifier": VERIFIER}), (401, {"error": "unknown"}))

    def test_google_refuses(self):
        """not ticked, not allowed, and Google failing, always in our own words"""
        self.equal(self.back(self.state(), "&error=access_denied"), "daily-error=refused")
        self.equal(self.back(self.state(), "&error=made-up%20detail"), "daily-error=google")
        self.equal(self.back(self.state(), ""), "daily-error=google")
        for scope in ["", "openid", SCOPE + ".other", SCOPE.removesuffix(".file")]:
            self.cf.reset()
            self.cf.set("google", {"token": REFRESH, "scope": scope})
            self.equal(self.back(self.state()), "daily-error=not-ticked", scope)
        for google in [{"scope": SCOPE}, {"down": True}, {"says": [{"error": "made-up detail"}, 500]}, {"says": ["text"]}, {"says": [None]}]:
            self.cf.set("google", google)
            self.assertIn(self.back(self.state(), "&code=n"), ["daily-error=google", "daily-error=not-ticked"])
            self.cf.set("used", {})
        self.equal(self.cf.get("writes"), [])
        self.cf.set("google", {"token": REFRESH, "scope": "openid " + SCOPE})
        self.cf.set("broken", True)
        self.equal(self.back(self.state()), "daily-error=store")
        self.assertNotIn("detail", "".join(self.cf.get("answers")))

    def test_permission_gone(self):
        """a permission that is gone ends the connection, a failure does not"""
        key = self.sign_in()
        for google in [{"down": True}, {"says": [{"error": "invalid_client"}, 401]}, {"says": [{}]}, {"says": [{"error": "internal"}, 500]}]:
            self.cf.set("google", google)
            self.equal(self.post("/token", {"key": key}), (502, {"error": "google"}))
        self.equal(self.places(), ["phone"])
        self.cf.set("google", {"says": [{"error": "invalid_grant", "error_description": "made-up detail"}, 400]})
        self.equal(self.post("/token", {"key": key}), (401, {"error": "revoked"}))
        self.equal(self.places(), [])

    def test_origin(self):
        """another web page gets nothing, and the store is not read"""
        for path in ["/auth/finish", "/token", "/disconnect", "/leetcode"]:
            for origin in [None, "null", "https://other.test", "https://daily.test.other.test", "http://daily.test", HOST]:
                answer = self.cf.call("POST", path, origin=origin, body=json.dumps({"key": "ab" * 32}))
                self.equal((answer["status"], answer["text"]), (403, '{"error":"origin"}'))
                self.assertNotIn("access-control-allow-origin", answer["headers"])
                self.equal(self.cf.call("OPTIONS", path, origin=origin)["status"], 403)
            asked = self.cf.call("OPTIONS", path, origin="https://daily.test")
            self.equal((asked["status"], asked["headers"]["access-control-allow-origin"]), (204, "https://daily.test"))
        self.equal([self.cf.get("reads"), self.cf.get("asked")], [0, []])

    def test_broken_requests(self):
        """too large, broken, or of another shape: refused before the store is read"""
        key = "ab" * 32
        self.equal(self.post("/token", json.dumps({"key": key}) + " " * 4096), (413, {"error": "size"}))
        bad = ["", "{", "null", "[]", '"x"', "{}", json.dumps([key]), json.dumps({"key": key, "more": "x"}), json.dumps({"key": [key]}), json.dumps({"key": key + "\n"}), json.dumps({"key": key.upper()}), '{"__proto__":{"key":"%s"}}' % key]
        for body in bad:
            for path in ["/token", "/disconnect", "/auth/finish", "/leetcode"]:
                self.equal(self.post(path, body), (400, {"error": "request"}), body)
        for path in ["", "?challenge=", "?challenge=zz", f"?challenge={CHALLENGE}&x=1", f"?challenge={CHALLENGE}&challenge={CHALLENGE}"]:
            self.equal(self.cf.call("GET", "/auth/start" + path)["headers"]["location"], APP + "#daily-error=request")
        self.equal([self.cf.get("reads"), self.cf.get("asked")], [0, []])

    def test_other_addresses(self):
        """everything else is 404"""
        for method, path in [("GET", "/"), ("GET", "/token"), ("POST", "/auth/start"), ("GET", "/try/"), ("PUT", "/token"), ("HEAD", "/auth/start"), ("POST", "/constructor"), ("GET", "/auth/start/"), ("GET", "/auth/start?challenge=" + "a" * 5000)]:
            self.equal(self.cf.call(method, path)["status"], 404, path[:30])
        self.equal(self.cf.call("GET", "/auth/start?challenge=" + CHALLENGE, host="http://worker.test")["status"], 404)

    def test_store_holds_nothing_readable(self):
        """what the store holds is not readable, and a changed or moved entry is refused"""
        code = self.code()
        seen = json.dumps(self.cf.get("entries"))
        key = self.post("/auth/finish", {"code": code, "verifier": VERIFIER})[1]["key"]
        seen += json.dumps(self.cf.get("entries"))
        for secret in [REFRESH, code, key, CHALLENGE, VERIFIER, "made-up"]:
            self.assertNotIn(secret, seen)
        place, entry = next(iter(self.cf.get("entries").items()))
        value = json.loads(entry["text"])
        box = value["box"]
        other = "phone:" + "0" * 64
        bad = [{**value, "box": box[:20] + ("A" if box[20] != "A" else "B") + box[21:]}, {**value, "box": ""}, {**value, "box": 1}, {**value, "v": 2}, {}, None]
        for text in [json.dumps(b) for b in bad] + ["", "{"]:
            self.cf.set("entries", {place: {**entry, "text": text}})
            self.equal(self.post("/token", {"key": key}), (401, {"error": "unreadable"}), text)
        second = self.back(self.state(), "&code=second").removeprefix("daily-code=")
        key2 = self.post("/auth/finish", {"code": second, "verifier": VERIFIER})[1]["key"]
        place2 = next(k for k in self.cf.get("entries") if k not in (place, other))
        self.cf.set("entries", {place2: entry})
        self.equal(self.post("/token", {"key": key2}), (401, {"error": "unreadable"}), "moved to another key")
        self.equal(self.post("/disconnect", {"key": key2}), (200, {"ok": True}), "and can still be ended")

    def test_disconnect(self):
        """Disconnect calls nothing at Google, ends only its own connection, and made-up keys delete nothing"""
        one, two = self.sign_in(), self.post("/auth/finish", {"code": self.back(self.state(), "&code=b").removeprefix("daily-code="), "verifier": VERIFIER})[1]["key"]
        self.cf.set("asked", [])
        self.cf.set("deletes", [])
        self.equal(self.post("/disconnect", {"key": "ab" * 32}), (401, {"error": "unknown"}))
        self.equal(self.cf.get("deletes"), [])
        self.equal(self.post("/disconnect", {"key": one}), (200, {"ok": True}))
        self.equal(self.cf.get("asked"), [])
        self.equal(self.post("/token", {"key": two})[0], 200)

    def test_no_secret_in_answers(self):
        """no answer holds a secret, nothing is logged, nothing is kept by the browser"""
        key = self.sign_in()
        self.post("/token", {"key": key})
        self.cf.set("google", {"down": True})
        self.post("/token", {"key": key})
        self.post("/disconnect", {"key": key})
        answers = self.cf.get("answers")
        for secret in [REFRESH, SETTINGS["GOOGLE_CLIENT_SECRET"], STORE_KEY, VERIFIER]:
            self.assertNotIn(secret, "".join(answers))
        self.equal(sum(key in a for a in answers), 1, "the key is given once")
        self.equal([json.loads(a)["headers"].get("cache-control") for a in answers], ["no-store"] * len(answers))
        self.equal(self.cf.get("logged"), [])
        code = "".join(p.read_text("utf-8") for p in (DAILY / "worker").glob("*.js"))
        self.assertNotRegex(code, r"console\.|innerHTML|/revoke")

    def test_settings(self):
        """a missing or wrong setting stops, and the laptop's address needs its own switch"""
        local = "http://127.0.0.1:8321/Inktop/"
        path = "/auth/start?challenge=" + CHALLENGE
        for app in ["", "nothing", "http://daily.test/Inktop/", "https://daily.test/Inktop", "https://daily.test/?x=/", "https://daily.test/#/", "https://a@daily.test/", local]:
            self.cf.reset(APP_URL=app)
            answer = self.cf.call("GET", path)
            self.equal((answer["status"], answer["text"]), (500, "setup"), app)
            self.equal(self.post("/token", {"key": "ab" * 32}, origin="http://127.0.0.1:8321"), (500, {"error": "setup"}))
        for address, on, status in [(local, "yes", 302), (local, "no", 500), ("http://localhost:8321/Inktop/", "yes", 500), ("http://127.0.0.1:8321/", "yes", 500)]:
            self.cf.reset(APP_URL=address, LOCAL_TEST=on)
            self.equal(self.cf.call("GET", path)["status"], status, address)
        for name in ["GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET", "STORE_KEY"]:
            for value in ["", " \n"] + (["c2hvcnQ=", "%%%"] if name == "STORE_KEY" else []):
                self.cf.reset(**{name: value})
                self.equal(self.cf.call("GET", path)["headers"]["location"], APP + "#daily-error=setup", name)
        self.cf.reset(STORE_KEY=STORE_KEY + "\n")
        self.equal(len(self.sign_in()), 64, "the line end that a command adds does no harm")

    def test_limit(self):
        """20 calls a minute for each address, and without the limit it works too"""
        self.cf.set("limit", 20)
        found = [self.post("/token", {"key": "ab" * 32}, ip="192.0.2.7")[0] for _ in range(21)]
        self.equal(found, [401] * 20 + [429])
        self.equal(self.cf.get("reads"), 20)
        self.equal(self.cf.call("GET", "/auth/start?challenge=" + CHALLENGE, ip="192.0.2.7")["headers"]["location"], APP + "#daily-error=busy")
        self.equal(self.post("/token", {"key": "ab" * 32}, ip="192.0.2.8")[0], 401)

    def test_leetcode(self):
        """only the two fixed questions are passed on, and nothing is stored"""
        data = {"activeDailyCodingChallengeQuestion": {"date": "2026-12-27", "question": {"questionFrontendId": "9001"}}}
        text = json.dumps({"data": data})
        self.cf.set("leetcode", {"today": text, "user": '{"data":{"matchedUser":null},"errors":[{"message":"made-up detail"}]}'})
        self.equal(self.post("/leetcode", {"ask": "today"}), (200, {"status": 200, "bytes": len(text), "data": data}))
        status, answer = self.post("/leetcode", {"ask": "user", "user": "made_up-1"})
        self.equal((status, answer["data"]), (200, {"matchedUser": None}))
        self.equal(json.loads(self.cf.get("asked")[1]["body"])["variables"], {"username": "made_up-1"})
        for body in [{"ask": "other"}, {"ask": "today", "user": "x"}, {"ask": "user"}, {"ask": "user", "user": ""}, {"ask": "user", "user": 'x"}'}, {"ask": "user", "user": "a" * 61}, {"ask": "today", "query": "x"}]:
            self.equal(self.post("/leetcode", body)[0], 400, body)
        self.equal(len(self.cf.get("asked")), 2)
        for more, wanted in [({"status": 403, "today": "<html>made-up detail"}, [403, 20]), ({"status": 200, "today": "<html>"}, [200, 6]), ({"today": "x" * (2 << 20)}, [200, 1 << 20]), ({"down": True}, [0, 0])]:
            self.cf.set("leetcode", more)
            self.equal(self.post("/leetcode", {"ask": "today"}), (502, {"error": "leetcode", "status": wanted[0], "bytes": wanted[1]}))
        self.equal([self.cf.get("writes"), self.cf.get("reads")], [[], 0])
        self.assertNotIn("detail", "".join(self.cf.get("answers")))

    def test_settings_files(self):
        """the example files: logs off, no second address, nobody's own values"""
        for name in ["wrangler.example.toml", "wrangler.try.example.toml"]:
            text = (DAILY / "worker" / name).read_text("utf-8")
            self.assertRegex(text, r"\[observability\]\nenabled = false")
            self.assertIn("preview_urls = false", text)
            self.equal(re.findall(r"^id = .*", text, re.M), ['id = "PUT-THE-ID-HERE"'])
            self.equal("LOCAL_TEST" in text, "try" in name)
            self.assertNotRegex(text, r"workers\.dev|github\.io")
        ignored = (DAILY / ".gitignore").read_text("utf-8").split("\n")
        for name in ["worker/wrangler.toml", "worker/wrangler.try.toml", ".wrangler/", ".dev.vars"]:
            self.assertIn(name, ignored)


if __name__ == "__main__":
    unittest.main()
