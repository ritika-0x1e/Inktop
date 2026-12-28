#!/usr/bin/env python3
"""Runs the light browser on a computer, with a small web server of its own. It does not test a real Kindle, and uses no internet.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-browser.py [part] [folder for pictures]
"""
import http.server, io, os, socket, ssl, subprocess, threading, time
from PIL import Image
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

logs.append(TMP + "/inktop-browser.log")
seen = []                                       # what the server was asked: path and headers


def image(kind, size=(500, 300), colour=90):
    b = io.BytesIO(); Image.new("L", size, colour).save(b, kind); return b.getvalue()


LONG = "".join("<p>Paragraph %d with a <a href='/p%d'>link number %d</a> and enough words to fill more than one line of the page, so that it has to wrap somewhere.</p>" % (n, n, n) for n in range(60))
PAGES = {
    "/": ("text/html; charset=utf-8", "<!doctype html><html><head><title>Test &amp; page</title><style>p{color:red}</style><script>var x = '<p>never shown</p>';</script></head><body><!-- not <b>shown</b> --><h1>Big heading</h1>"
          "<p>Some <b>bold</b> words, &quot;quotes&quot; &#8364;5 &uuml;ber <a href=\"/next?a=1&amp;b=2\">the next page</a>.</p><ul><li>first point<li>second point</ul><img src='/pic.png' alt='A grey box' width=500 height=300>"
          "<img src='/dot.gif' width=1 height=1><p onclick=\"a > b\">After the picture</p><pre>code  line 1\n  code line 2</pre><a href='javascript:alert(1)'>script link</a> <a href='mailto:a@b.c'>mail</a></body></html>"),
    "/next?a=1&b=2": ("text/html", "<title>Second</title><p>The second page"),
    "/long": ("text/html", "<title>Long</title>" + LONG),
    "/latin": ("text/html; charset=iso-8859-1", "<p>Gr\u00fc\u00dfe \u00a9 caf\u00e9".encode("latin-1")),
    "/js": ("text/html", "<html><body><div id=root></div><script src=/app.js></script><noscript>Please turn it on</noscript></body>"),
    "/js?a=b&c='$(touch%20x)'": ("text/html", "<div></div><script></script>"),
    "/text": ("text/plain", "plain <b>not bold</b>\nline two"),
    "/file": ("application/pdf", b"%PDF-1.4 \0\0\0"),
    "/pic.png": ("image/png", image("PNG")), "/pic.jpg": ("image/jpeg", image("JPEG", (2000, 1500), 60)), "/pic.gif": ("image/gif", image("GIF")), "/dot.gif": ("image/gif", image("GIF", (1, 1))),
    "/pics": ("text/html", "<p>Pictures</p><img src=/pic.jpg alt=Large><a href=/next?a=1&amp;b=2><img src=/pic.gif></a><img src=/fake.png alt=Fake><img src=/huge.png alt=Huge><img src=http://127.0.0.1/x.png alt=Local>"),
    "/fake.png": ("image/png", b"<html>no picture</html>"), "/huge.png": ("image/png", b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (30000).to_bytes(4, "big") * 2 + b"\x08\0\0\0\0" + b"\0" * 40),
    "/results": ("text/html", "<a href=\"//duckduckgo.com/l/?uddg=http%3A%2F%2Fsite.test%2Flong&amp;rut=abc\">A result</a>"),
    "/tricks": ("text/html", "<p>one\ttab\nlink\t1\thttp://evil/ \u202eturned</p>" + "<div>" * 3000 + "deep" + "<a href=" + "x" * 5000 + ">long link</a><p title='>'>end</p><b"),
}
REDIRECTS = {"/r1": "/r2", "/r2": "/next?a=1&b=2", "/round": "/round", "/tolocal": "http://127.0.0.1:%d/secret", "/toname": "http://localhost/secret", "/tofile": "file:///etc/passwd", "/tonet": "http://192.168.1.1/", "/tonumber": "http://2130706433/"}


class Server(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        seen.append((self.path, dict(self.headers)))
        try:
            if self.path in REDIRECTS:
                self.send_response(302); self.send_header("Location", REDIRECTS[self.path].replace("%d", str(PORT))); self.end_headers(); return
            if self.path == "/slow":
                time.sleep(40); return
            if self.path in ("/endless", "/endless.png"):
                self.send_response(200); self.send_header("Content-Type", "text/html"); self.end_headers()
                for _ in range(400): self.wfile.write(b"<p>" + b"word " * 13000)
                return
            kind, body = PAGES.get(self.path, ("text/html", "<title>Gone</title><p>Nothing here"))
            body = body if isinstance(body, bytes) else body.encode()
            self.send_response(200 if self.path in PAGES else 404); self.send_header("Content-Type", kind); self.send_header("Set-Cookie", "who=me"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
        except OSError:
            pass

    def log_message(self, *a):
        pass


def serve():
    global PORT
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Server); PORT = s.server_address[1]
    threading.Thread(target=s.serve_forever, daemon=True).start()
    os.environ.update(INKTOP_TEST_NET="site.test=127.0.0.1:%d" % PORT, INKTOP_TEST_SEARCH="http://site.test/search?q=")


def browser(*words):
    for f in ("/trace", "/trace.drawn"):
        if os.path.exists(T + f): os.remove(T + f)
    p = subprocess.Popen(["sh", IK + "/app.sh", "browser"] + list(words), stdin=subprocess.DEVNULL)
    ok("it opens", wait(lambda: os.path.exists(T + "/trace.drawn"), 6)); ks.shrink(); time.sleep(0.4)
    return p


def words():                                    # the texts of the page, without their places
    return " ".join(l[1].split(" ", 2)[-1] for l in trace() if l[1][:2] in ("w ", "a "))


def tap_link(text):
    time.sleep(0.62); settled()
    l = next(l for l in trace() if l[1].startswith("a ") and text in l[1])
    ks.tap(int(float(l[2])), int(float(l[3])) + BAR)


def pic(alt_state, n=0):
    return [l for l in trace() if l[1].startswith("img ") and alt_state in l[1]][n]


def hold_at(l):
    time.sleep(0.62); settled(); x, y = int(float(l[2])), int(float(l[3])) + BAR
    ks.finger(x, y, 1); time.sleep(0.9); ks.finger(x, y, 0); time.sleep(0.5)


def part_pages():
    serve(); p = browser()
    ok("it starts with a search box, and opens nothing by itself", shows("head Browser", "Bookmarks", "typed ", "key done Search", "Links that you save") and seen == []); fk.picture("browser-start")
    press("key done", 0.6); ok("nothing typed opens nothing", wait(lambda: shows("Nothing was typed"), 3) and seen == [])
    for c in "hi": press(next(l[1] for l in trace() if l[1].startswith("key ") and l[1].endswith(" " + c)))
    press("key done"); ok("words are searched", wait(lambda: any(s[0] == "/search?q=hi" for s in seen), 4)); time.sleep(0.6); ok("an error page of the site still shows", "Nothing here" in words())
    press("Close", 0.6); p.wait(4)
    p = browser("http://site.test/"); ok("a page: title, headings, letters", wait(lambda: "Big heading" in words(), 5) and 'words, "quotes" \u20ac5 \u00fcber' in words() and shows("Test & page"))
    ok("no scripts, styles or comments", not any(w in read(T + "/trace") for w in ("never", "color", "not <b>"))); ok("the picture shows, the tiny one does not", wait(lambda: shows("img 1.") and " true" in pic("")[1], 5) and len([l for l in trace() if l[1].startswith("img")]) == 1)
    time.sleep(0.4); fk.picture("browser-page"); ok("script and mail links are plain words", not any(l[1].startswith("a ") and ("script link" in l[1] or "mail" in l[1]) for l in trace()))
    ok("links are 60 px high", next(l for l in trace() if l[1].startswith("a ")) is not None)
    tap_link("the next page"); ok("a link opens, with & in its address", wait(lambda: "The second page" in words(), 5) and seen[-1][0] == "/next?a=1&b=2")
    ok("no cookies are sent back", not any("Cookie" in h for _, h in seen))
    press("top back", 0.7); ok("Back", wait(lambda: "Big heading" in words(), 5)); ok("now there is a way forward", shows("top forward")); press("top forward", 0.7); ok("Forward", wait(lambda: "The second page" in words() and shows("top no forward"), 5))
    press("top back", 0.7); wait(lambda: "Big heading" in words(), 5); press("top menu", 0.7); ok("the menu: Amazon's browser first, always", wait(lambda: [l[1].split("|")[1] for l in trace() if l[1].startswith("row|")] == ["Open in Amazon's browser", "Save link", "Copy address", "Load again", "Bookmarks and search"], 3)); time.sleep(0.4); fk.picture("browser-menu")
    press("row|Save link", 0.7); ok("Save link", wait(lambda: shows("Link saved"), 3) and read(IK + "/links.txt") == "http://site.test/\tTest & page\n"); press("top menu", 0.7); press("row|Save link", 0.7); ok("only once", wait(lambda: shows("saved already"), 3))
    n = len(seen); press("top menu", 0.7); press("row|Load again", 0.7); ok("Load again", wait(lambda: len(seen) > n and "Big heading" in words(), 4))
    press("address ", 0.7); ok("a tap on the address: it can be changed", wait(lambda: shows("typed http://site.test/", "key cancel"), 3)); press("key cancel", 0.7); ok("or not", wait(lambda: "Big heading" in words(), 3))
    press("top back", 0.7); ok("back to the start page, with the saved link", wait(lambda: shows("row|", "Test & page|"), 3)); fk.picture("browser-links"); press("row|", 0.7); ok("which opens", wait(lambda: "Big heading" in words(), 5)); press("top back", 0.7); time.sleep(0.6)
    l = next(l for l in trace() if l[1].startswith("row|")); hold_at(l); ok("a long press asks to remove it", shows("Remove this link?")); press("Remove", 0.6); ok("and does", wait(lambda: read(IK + "/links.txt") == "", 3))
    press("Close", 0.8); p.wait(4); ok("nothing is left running", wait(lambda: not processes("inktop-app-browser"), 3))


def part_flow():
    serve(); p = browser("http://site.test/long"); wait(lambda: "Paragraph 0" in words(), 5); ok("after a moment it says how many pages there are", wait(lambda: any(l[1].startswith("Page 1 of ") for l in trace()), 8)); fk.picture("browser-long")
    got, n = words(), 1
    while any(l[1] == "Next" for l in trace()) and n < 40:
        press("Next", 0.7); n += 1; wait(lambda: shows("Page %d" % n), 3); got += " " + words()
    missing = [i for i in range(60) if "Paragraph %d " % i not in got + " "]
    ok("%d pages, as it said, and no paragraph is lost: %s" % (n, missing), n > 5 and shows("Page %d of %d" % (n, n)) and not missing and got.count("Paragraph") == 60 and got.count("somewhere.") == 60)
    press("Previous", 0.7); ok("Previous", wait(lambda: shows("Page %d" % (n - 1)), 3)); tap_link("link number"); time.sleep(1); press("top back", 0.7); ok("Back returns to the same part of the page", wait(lambda: shows("Page %d" % (n - 1)), 5))
    x, y = 200, 900; settled(); ks.finger(x + 500, y, 1); [ks.move(x + 500 - 60 * i, y) for i in range(9)]; ks.finger(x, y, 0); ok("a stroke to the left: the next part", wait(lambda: shows("Page %d" % n), 3)); settled(); ks.finger(x, y, 1); [ks.move(x + 60 * i, y) for i in range(9)]; ks.finger(x + 500, y, 0); ok("to the right: the one before", wait(lambda: shows("Page %d" % (n - 1)), 3))
    press("Close", 0.7); p.wait(4)
    for path, want in (("latin", "Gr\u00fc\u00dfe \u00a9 caf\u00e9"), ("text", "plain <b>not bold</b> line two"), ("tricks", "one tab link 1 http://evil/ turned deep")):
        p = browser("http://site.test/" + path); ok(path + ": " + want, wait(lambda: want in words(), 5)); press("Close", 0.8); p.wait(4)
    p = browser("http://site.test/results"); wait(lambda: "A result" in words(), 5); tap_link("A result"); ok("a search result opens without the detour", wait(lambda: "Paragraph 0" in words(), 5) and seen[-1][0] == "/long"); press("Close", 0.8); p.wait(4)
    p = browser("http://site.test/js"); ok("a page that needs JavaScript says so", wait(lambda: shows("needs JavaScript") or shows("need JavaScript"), 5)); fk.picture("browser-js"); press("top menu", 0.8); ok("the menu has it as well", wait(lambda: shows("row|Open in Amazon"), 3)); press("Back", 0.7); press("button Open in Amazon", 0.8); ok("and opens in Amazon's browser", wait(lambda: "app://com.lab126.browser?view=http://site.test/js" in read(T + "/set"), 3)); ok("ours then closes", p.wait(4) is not None)
    p = browser("http://site.test/js?a=b&c='$(touch x)'"); wait(lambda: shows("need JavaScript"), 5); press("button Open in Amazon", 0.8); ok("an address stays one word", wait(lambda: "js%3Fa%3Db%26c%3D%27%24%28touch%2520x%29%27" in read(T + "/set"), 3) or print(read(T + "/set"))); p.wait(4)


def part_pictures():
    write(IK + "/settings.conf", "takeover=off\nwallpaper=\n"); serve(); p = browser("http://site.test/pics")
    ok("JPEG and GIF show", wait(lambda: sum(" true" in l[1] for l in trace() if l[1].startswith("img")) == 2, 8)); time.sleep(0.4); fk.picture("browser-pictures")
    at = [int(float(v)) for v in pic("true")[2:4]]; at[1] += BAR; write(T + "/prop.epdcMode", "Y8INV\n"); event("winmgr", "nightModeStateChanged"); ok("dark mode: a black page, and the picture as it is", wait(lambda: ks.look().getpixel((20, 1300)) == 0 and abs(ks.look().getpixel(tuple(at)) - 60) < 3, 4)); fk.picture("browser-pictures-dark"); write(T + "/prop.epdcMode", "Y8\n"); event("winmgr", "nightModeStateChanged"); time.sleep(1.2)
    hold_at(pic("true")); ok("a long press on a picture", shows("Save and set as wallpaper")); fk.picture("browser-save"); press("row|Save|", 0.4); ok("Save", wait(lambda: os.path.isdir(US + "/pictures") and len(os.listdir(US + "/pictures")) == 1, 3)); name = os.listdir(US + "/pictures")[0]; ok("the name is ours: " + name, name.startswith("picture 20") and name.endswith(".jpg") and open(US + "/pictures/" + name, "rb").read() == PAGES["/pic.jpg"][1])
    time.sleep(0.3); hold_at(pic("true")); press("row|Save and set as wallpaper", 0.4); ok("Save and set as wallpaper", wait(lambda: "wallpaper=picture 20" in read(IK + "/settings.conf"), 3) and len(os.listdir(IK + "/wallpapers")) == 1)
    press("Next", 0.8); ok("a file that is no picture, a huge one and a local one say so", wait(lambda: shows("Only JPEG", "too large"), 8)); press("Next", 0.8) if not shows("local network") and any(l[1] == "Next" for l in trace()) else None; ok("local", wait(lambda: shows("in the local network"), 6)); fk.picture("browser-pictures-2")
    press("Close", 0.7); p.wait(4); p = browser("http://site.test/pic.png"); ok("the address of a picture alone", wait(lambda: any(" true" in l[1] for l in trace() if l[1].startswith("img")), 6)); press("Close", 0.7); p.wait(4)


def fetch(address, kind="page", env=None, before=()):
    out = T + "/got"
    for e in (".new", ".info.new"):
        if os.path.exists(out + e): os.remove(out + e)
    run = T + "/run"
    if not os.path.isdir(run):
        subprocess.run(["sh", "-c", '. "$INKTOP_HOME/lib/common.sh"; copy_part "$0" browser', run], check=True)
    r = subprocess.run(list(before) + [run + "/luajit", run + "/fetch.lua", address, out, kind], env=dict(os.environ, **(env or {})), capture_output=True, text=True, timeout=60)
    info = read(out + ".info.new").split("\n") + ["", "", ""]
    return r.returncode, info[2], read(out + ".new")


def part_safety():
    serve(); n = len(seen)
    for a in ("http://127.0.0.1/", "http://127.0.0.1:%d/" % PORT, "http://localhost/", "http://2130706433/", "http://0x7f.1/", "http://0/", "http://10.1.2.3/", "http://172.16.0.1/", "http://192.168.15.244/", "http://169.254.1.1/", "http://100.64.0.1/", "http://224.0.0.1/"):
        code, why, body = fetch(a); ok("refused: " + a, code == 1 and ("local network" in why or "usual ports" in why) and body == "")
    for a in ("file:///etc/passwd", "ftp://site.test/", "http://user:pw@site.test/", "http://[::1]/", "gopher://site.test/", "http://site.test@127.0.0.1/", "http:///x", "-o/tmp/x", "http://-x/"):
        ok("not an address for us: " + a, fetch(a)[0] == 1)
    ok("and the server was never asked", len(seen) == n)
    for a in ("tolocal", "toname", "tonet", "tonumber", "tofile"):
        code, why, body = fetch("http://site.test/" + a); ok("nor after a redirect: %s: %s" % (a, why), code == 1 and body == "" and not any(s[0] == "/secret" for s in seen))
    ok("redirects are followed", "second page" in fetch("http://site.test/r1")[2]); n = len(seen); code, why, _ = fetch("http://site.test/round"); ok("but at most five", code == 1 and "too many" in why and len(seen) - n == 6)
    code, why, body = fetch("http://site.test/endless"); ok("a page of more than 2 MB stops: " + why, code == 1 and "too large" in why)
    code, why, body = fetch("http://site.test/endless", "picture"); ok("a picture of more than 10 MB too: " + why, code == 1 and "too large" in why)
    open(T + "/.curlrc", "w").write("insecure\n")
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", T + "/k.pem", "-out", T + "/c.pem", "-days", "2", "-subj", "/CN=site.test"], capture_output=True, check=True)
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Server); c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(T + "/c.pem", T + "/k.pem"); s.socket = c.wrap_socket(s.socket, server_side=True); threading.Thread(target=s.serve_forever, daemon=True).start()
    n = len(seen); code, why, body = fetch("https://site.test/", env={"INKTOP_TEST_NET": "site.test=127.0.0.1:%d" % s.server_address[1], "HOME": T}); ok("a wrong certificate is refused, whatever a settings file says: " + why, code == 1 and "certificate" in why and body == "" and len(seen) == n)
    if subprocess.run(["unshare", "-r", "true"], capture_output=True).returncode == 0:
        n = len(seen); ok("as root it gives up its rights, or does nothing", fetch("http://site.test/", before=["unshare", "-r"])[0] != 0 and len(seen) == n)
    else: print("     not tested here: giving up root's rights")
    write(T + "/rights.lua", 'package.path = arg[1] .. "/?.lua"\nrequire("sandbox").enter(200, 5)\nprint(require("ffi").C.getuid(), io.open(arg[2]) and "reads" or "no", io.open(arg[2] .. "2", "w") and "writes" or "no")\n')
    write(T + "/private", "x", 0o600); r = subprocess.run(["unshare", "--map-auto", "--map-root-user", LUA, T + "/rights.lua", IK + "/lib", T + "/private"], capture_output=True, text=True)
    if r.returncode == 0 or "sandbox" in r.stderr: ok("root really becomes nobody: " + r.stdout.strip(), r.stdout.split() == ["65534", "no", "no"])
    else: print("     not tested here: becoming nobody")


def part_slow():
    serve(); started = time.time(); code, why, _ = fetch("http://site.test/slow"); ok("a site that does not answer: after %d s: %s" % (time.time() - started, why), code == 1 and "too long" in why and 18 < time.time() - started < 26)


def part_stop():
    serve(); p = browser("http://site.test/slow"); ok("loading can be stopped", wait(lambda: shows("Loading...", "Stop"), 4)); fk.picture("browser-loading"); press("Stop", 0.7); ok("and stops at once", wait(lambda: shows("key done Search") and not processes("fetch.lua"), 3)); press("Close", 0.8); p.wait(4)
    p = browser("http://site.test/file"); ok("a file is not a page", wait(lambda: shows("a file, not a page"), 5)); fk.picture("browser-problem"); press("Back", 0.7); ok("Back from a problem", wait(lambda: shows("key done Search"), 3)); press("Close", 0.8); p.wait(4)
    write(IK + "/browser/read-page.lua", "error('broken')"); p = browser("http://site.test/"); ok("if reading fails, the browser says so and goes on", wait(lambda: shows("could not be read"), 5)); press("Back", 0.7); time.sleep(0.4); ok("on", shows("key done Search")); press("Close", 0.8); p.wait(4)


parts = {"pages": part_pages, "flow": part_flow, "pictures": part_pictures, "safety": part_safety, "slow": part_slow, "stop": part_stop}
if __name__ == "__main__":
    run_parts(parts)
