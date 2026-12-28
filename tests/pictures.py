#!/usr/bin/env python3
"""Takes pictures of Inktop's screens on a computer, light and dark, as the eye would see them. For looking at, it checks nothing.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/pictures.py <folder> [name of a screen]
Dark: ks.look() shows what the eye sees, with a display that does what was measured on the Kindle. Ends with an error when a page did not come. The strip of Amazon's status bar is left empty.
"""
import math, os, random, shutil, subprocess, sys, time
from PIL import Image, ImageDraw
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

missing = []
LOG = TMP + "/inktop-home.log"
MODE = "light"


def keep(name):
    im = ks.look()
    ImageDraw.Draw(im).rectangle((0, 0, 1072, BAR - 1), fill=0 if MODE == "dark" else 255)
    im.save("%s/%s-%s.png" % (OUT, name, MODE))


def mode(m):
    global MODE
    MODE = m
    write(T + "/prop.epdcMode", ("Y8INV" if m == "dark" else "Y8") + "\n")


def settings(**values):
    write(IK + "/settings.conf", "".join("%s=%s\n" % v for v in values.items()))


def weather(age=600, word="Partly cloudy", icon="partly-cloudy", now=21, low=18, high=27):
    write(TMP + "/inktop-weather", "weather-%s.svg\t%s\t%d\u00b0\t%d\u00b0\t%d\u00b0\t%d\n" % (icon, word, now, low, high, time.time() - age))


def home():
    for f in ("/trace", "/trace.drawn"):
        if os.path.exists(T + f):
            os.remove(T + f)
    subprocess.run(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    wait(lambda: os.path.exists(T + "/trace.drawn"), 8)
    ks.shrink()
    app(AMAZON)
    time.sleep(1.2)


def off():
    subprocess.run(["sh", IK + "/home/home.sh", "off"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)


def wallpapers():
    os.makedirs(IK + "/wallpapers", exist_ok=True)
    if os.path.exists(ROOT + "/wallpapers/ridges.png"):
        shutil.copy(ROOT + "/wallpapers/ridges.png", IK + "/wallpapers/")
    Image.new("L", (1072, 1448), 0).save(IK + "/wallpapers/black.png")
    Image.new("L", (1072, 1448), 255).save(IK + "/wallpapers/white.png")
    busy = Image.new("L", (1072, 1448), 230)
    d = ImageDraw.Draw(busy)
    for n in range(0, 2600, 90):
        d.line((n, 0, n - 1448, 1448), fill=30, width=36)
    busy.save(IK + "/wallpapers/busy.png")


PLACE = dict(latitude="52.5", longitude="13.4")


def shot_home():
    wallpapers()
    for m in ("light", "dark"):
        for paper in ("ridges", "black", "white", "busy", ""):
            mode(m); weather(); settings(wallpaper=paper and paper + ".png", **PLACE); home(); keep("home-" + (paper or "no-wallpaper"))
            if paper == "ridges":
                x, y = where("weather-"); ks.tap(x, y + BAR); time.sleep(0.6); keep("home-weather-tapped")
                x, y = where("gallery") if shows("gallery") else where("read.app"); ks.finger(x, y + BAR, 1); time.sleep(0.9)
                for step in range(8):
                    ks.finger(x + 20 * step, y + BAR + 40 * step, 1)
                time.sleep(0.3); keep("home-moving"); ks.finger(x + 160, y + BAR + 320, 0); time.sleep(0.3); keep("home-moved")
            off()


def shot_weather():
    wallpapers()
    for m in ("light", "dark"):
        mode(m)
        for name, values in {"longest": dict(now=-18, low=-28, high=-17), "old": dict(age=4 * 3600), "too-old": dict(age=13 * 3600), "sunny": dict(word="Sunny", icon="clear", now=5, low=1, high=9)}.items():
            weather(**values); settings(wallpaper="ridges.png", **PLACE); write(T + "/prop.cmState", "NA\n"); home(); keep("home-weather-" + name)
            if name == "longest":
                x, y = where("weather-"); ks.tap(x, y + BAR); time.sleep(0.6); keep("home-weather-longest-tapped")
            off()
        settings(wallpaper="ridges.png"); home(); keep("home-weather-no-place"); off()


def shot_kinds():                               # all seven kinds of weather, side by side in one picture
    wallpapers()
    for m in both():
        sheet = Image.new("L", (480 * 2, 250 * 4), 128)
        for n, (icon, word) in enumerate((("clear", "Sunny"), ("partly-cloudy", "Partly cloudy"), ("cloudy", "Cloudy"), ("fog", "Fog"), ("rain", "Rain"), ("snow", "Snow"), ("thunder", "Storm"))):
            weather(word=word, icon=icon); settings(wallpaper="ridges.png" if n % 2 else "", **PLACE); home(); shows("weather-" + icon) or missing.append(icon)
            sheet.paste(ks.look().crop((562, BAR, 1036, BAR + 244)), (480 * (n % 2), 250 * (n // 2))); off()
        sheet.save("%s/weather-kinds-%s.png" % (OUT, m))


def shot_tapped():
    wallpapers()
    for m in both():
        weather(); settings(wallpaper="ridges.png", **PLACE); home(); x, y = where("gallery"); ks.finger(x, y + BAR, 1); time.sleep(0.2); keep("home-tapped"); off(); ks.finger(x, y + BAR, 0)


def scene(seed, size=(900, 1200)):              # hills under a sky, drawn, so that no picture from elsewhere is needed
    r = random.Random(seed); w, h = size; im = Image.new("L", size, r.randint(150, 235)); d = ImageDraw.Draw(im)
    x, y, s = r.randint(w // 5, w * 4 // 5), r.randint(h // 8, h // 3), w // 12
    d.ellipse((x - s, y - s, x + s, y + s), fill=r.choice((250, 60)))
    for n in range(4):
        base, wave, phase = h * (0.45 + 0.14 * n), h * r.uniform(0.03, 0.09), r.uniform(0, 6)
        d.polygon([(0, h)] + [(x, base + wave * math.sin(x / w * r.choice((5, 5.001)) + phase + n)) for x in range(0, w + 20, 20)] + [(w, h)], fill=170 - 42 * n)
    return im


def folder():                                   # a drive with a few things on it
    now = time.time()
    os.makedirs(US + "/Pictures/Trip", exist_ok=True)
    for n in range(11):
        path = US + "/Pictures/%s%s.jpg" % ("Trip/" if n > 6 else "", ("lake", "hills", "morning", "road", "sea", "forest", "harbour", "valley", "field", "bridge", "dunes")[n])
        scene(n, (1200, 900) if n % 3 == 0 else (900, 1200)).save(path); day = now - 86400 * (0, 0, 0, 0, 1, 1, 9, 30, 30, 30, 30)[n] - 60 * n
        os.utime(path, (day, day))
    os.makedirs(US + "/books/Old ones", exist_ok=True); scene(4, (900, 1200)).save(US + "/books/cover.png"); write(US + "/books/list.dat", "x" * 3000)        # one of every kind. At the top they would be protected
    write(US + "/books/notes.txt", "Things to buy\n\n- paper\n- ink\n- a new cable\n"); write(US + "/books/A long name of a book that does not fit on one line of the list.epub", "x" * 640000); write(US + "/books/old things.zip", "x" * 40000)
    write(US + "/documents/book.txt", "x"); write(US + "/koreader/history.lua", 'return { { ["file"] = "%s/documents/book.txt", ["time"] = 1 } }' % US)
    write(US + "/documents/book.sdr/metadata.txt.lua", 'return { ["doc_pages"] = 312, ["percent_finished"] = 0.42, ["doc_props"] = { ["title"] = "The Time Machine", ["authors"] = "H. G. Wells" } }')


class page:                                     # one of our screens, open for as long as the block lasts
    def __init__(self, part, *words): self.words = [part, *words]
    def __enter__(self):
        for f in ("/trace", "/trace.drawn"): os.path.exists(T + f) and os.remove(T + f)
        self.p = subprocess.Popen(["sh", IK + "/app.sh"] + self.words, stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        wait(lambda: os.path.exists(T + "/trace.drawn"), 8); ks.shrink(); time.sleep(0.8)
    def __exit__(self, *e):
        for p in processes("inktop-app-") + processes("app.sh"):
            try: os.kill(p, 9)
            except OSError: pass
        self.p.wait(5)


def go(label, shown=None, name=None, pause=0.7):        # tap, wait for these words, and keep a picture
    press(label, pause)
    if shown and not wait(lambda: shows(shown), 9): missing.append(shown); print("missing: " + shown)
    time.sleep(0.9)
    if name: keep(name)


def hold_on(label):
    settled(); x, y = where(label); ks.finger(x, y + BAR, 1); time.sleep(0.9); ks.finger(x, y + BAR, 0); time.sleep(0.6)


def keys(text): time.sleep(0.7); [press(next(l[1] for l in trace() if l[1].startswith("key ") and l[1].endswith(" " + c))) or time.sleep(0.05) for c in text]


def both():
    for m in ("light", "dark"):
        mode(m); yield m


BASE = dict(wallpaper="ridges.png", place="Berlin, Germany", **PLACE)


def shot_system():
    import json
    wallpapers(); folder()
    fk.serve(lambda path: (200, "application/json", json.dumps({"results": [dict(name="Springfield", admin1=a, country="United States", latitude=39.8 + n, longitude=-89.6) for n, a in enumerate(("Missouri", "Illinois", "Massachusetts", "Oregon"))]})), "places.test")
    os.environ["INKTOP_TEST_PLACES"] = "http://places.test/search?name="
    for m in both():
        weather(); settings(**BASE)
        with page("system"):
            keep("system"); go("row|Reset", "first place", "reset"); go("Cancel", "row|Clock"); go("Next", "row|About", "system-2"); go("row|About", "Largest", "about"); go("Back", "row|About"); go("Previous", "row|Clock"); go("row|Weather", "Change", "place"); go("Change", "key done", "place-typing"); keys("spring"); go("key done", "Which one?", "place-found")
        for style in ("bold", "classic"):
            settings(clock_style=style, **BASE)
            with page("system"): go("row|Clock", "clock|", "clock-" + style)
        settings(place="Berlin, Germany", **PLACE)
        with page("system"): go("row|Clock", "clock|", "clock-no-wallpaper")


def shot_dashboard():
    wallpapers(); folder()
    for m in both():
        weather()
        for name, values in {"dashboard": BASE, "dashboard-no-wallpaper": PLACE, "dashboard-dial": dict(BASE, clock_style="dial")}.items():
            settings(**values)
            with page("dashboard"): wait(lambda: shows("dashboard 1"), 9); time.sleep(0.8); keep(name)


def shot_note():
    for m in both():
        subprocess.run(["sh", "-c", '. "$INKTOP_HOME/lib/common.sh"; copy_part "$0" files', T + "/run"], check=True)
        os.path.exists(T + "/trace.drawn") and os.remove(T + "/trace.drawn")
        p = subprocess.Popen([T + "/run/luajit", T + "/run/note.lua", "The drive is in use", "A computer has the Kindle's drive. Eject it there, then try again."]); wait(lambda: os.path.exists(T + "/trace.drawn"), 6); ks.shrink(); time.sleep(0.8); keep("message"); p.kill(); p.wait()


def shot_files():
    folder()
    for m in both():
        settings()
        with page("files"):
            books = "row|" + US + "/books"; keep("files"); go(books, "head books", "files-kinds"); hold_on(books + "/notes.txt"); keep("files-actions"); go("Back"); go(books + "/notes.txt", "paper", "files-text"); go("Back")
            go(books + "/cover.png", "picture ", "files-picture"); go("Back", "row|"); go("Back to Kindle", "row|" + US + "/Pictures"); go("Menu", "Show system files"); go("row|Show system", "|mark\t", "files-system"); go("Menu", "Hide system files"); go("row|Hide system")
            go("row|" + US + "/Pictures", "head Pictures", "files-folder"); go("Select"); go("row|" + US + "/Pictures/hills.jpg"); go("row|" + US + "/Pictures/lake.jpg", "2 selected", "files-select"); go("Cancel")
            go("New", "key done", "files-new")


def shot_commands():
    for m in both():
        with page("saved"): keep("commands"); go("row|What", "MB, folder", "commands-result") if shows("row|What") else go(next(l[1] for l in trace() if "What fills" in l[1]), "MB, folder", "commands-result")


def shot_gallery():
    folder(); wallpapers(); shutil.copy(US + "/Pictures/sea.jpg", IK + "/wallpapers/sea.jpg"); [os.remove(IK + "/wallpapers/" + n) for n in ("black.png", "white.png", "busy.png")]
    for m in both():
        settings(**dict(BASE, wallpaper="sea.jpg"))
        with page("gallery"):
            time.sleep(4); keep("gallery"); p = "photo|" + US + "/Pictures/lake.jpg"; hold_on(p); keep("gallery-select"); go("photo|" + US + "/Pictures/hills.jpg"); go("Delete", "recycle", "gallery-delete"); go("Cancel"); go("Cancel")
            go(p, "picture ", "photo"); go("Menu", "row|Rotate", "photo-menu"); go("row|Details", "pixels", "photo-details"); go("Back", "row|Rotate"); go("row|Move", "Choose a folder"); go("row|" + US + "/Pictures", "Move here", "photo-move")


def shot_find():
    import io, json
    folder()
    def jpeg(im): b = io.BytesIO(); im.save(b, "JPEG"); return b.getvalue()
    def result(n): return dict(id="abc%03d" % n, url="http://walls.test/w/abc%03d" % n, purity="sfw", dimension_x=1000, dimension_y=1500, file_size=300000, file_type="image/jpeg", path="http://walls.test/full/wallhaven-abc%03d.jpg" % n, thumbs=dict(original="http://walls.test/orig/abc%03d.jpg" % n))
    fk.serve(lambda path: (200, "application/json", json.dumps(dict(data=[result(n) for n in range(100, 118)], meta=dict(last_page=1)))) if "search" in path else (200, "image/jpeg", jpeg(scene(int(path[-7:-4]), (1000, 1500) if "full" in path else (300, 450)))), "walls.test")
    os.environ["INKTOP_TEST_WALLPAPERS"] = "http://walls.test/api/v1/search?purity=100"
    for m in both():
        settings()
        with page("gallery"):
            go("Find wallpapers", "key done", "find"); keys("hills"); go("key done", "result "); time.sleep(3); keep("find-results"); go("result abc104", "found ", "find-one")


ARTICLE = "<title>The history of paper</title><h1>The history of paper</h1><p>Paper was first made in <a href='/a'>China</a> about two thousand years ago, from old cloth and the bark of trees. It was light, cheap and easy to write on.</p><img src='/p.jpg' width=900 height=500 alt='Hills'><h2>The first mills</h2><p>The first <a href='/b'>paper mills</a> in Europe used water to beat the fibres. " + "One sheet after the other was lifted out of the vat, pressed and hung up to dry. " * 9 + "</p><ul><li>Cloth<li>Bark<li>Grass</ul><p>" + "Later came machines, and paper became an everyday thing. " * 30


def shot_browser():
    import io
    def jpeg(): b = io.BytesIO(); scene(3, (900, 500)).save(b, "JPEG"); return b.getvalue()
    fk.serve(lambda path: (200, "image/jpeg", jpeg()) if path == "/p.jpg" else (200, "text/html", "<div id=root></div><script src=/a.js></script>") if path == "/js" else (200, "text/html", ARTICLE), "site.test")
    for m in both():
        settings(); os.path.exists(IK + "/links.txt") and os.remove(IK + "/links.txt")
        with page("browser"): keep("browser-start-empty")
        write(IK + "/links.txt", "http://site.test/paper\tThe history of paper\nhttp://site.test/tea\tHow to make tea\n")
        with page("browser"): keep("browser-start")
        with page("browser", "http://site.test/paper"): wait(lambda: shows("img 1."), 6); time.sleep(3); keep("browser-page"); go("top menu", "row|Copy", "browser-menu"); go("Back"); go("Next", "Page 2", "browser-page-2")
        with page("browser", "http://site.test/js"): wait(lambda: shows("JavaScript"), 6); time.sleep(0.6); keep("browser-needs-javascript")


SHOTS = {n[5:]: f for n, f in list(globals().items()) if n.startswith("shot_")}
if __name__ == "__main__":
    OUT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 and os.path.isdir(sys.argv[1]) else sys.exit(__doc__)
    names = sys.argv[2:] or list(SHOTS)
    if len(names) == 1:
        setup()
        SHOTS[names[0]]()
        sys.exit(bool(missing))
    else:                                       # side by side, each on a screen of its own
        jobs = [subprocess.Popen([sys.executable, sys.argv[0], OUT, n], stdin=subprocess.DEVNULL) for n in names]
        sys.exit(any([j.wait() for j in jobs]))
