#!/usr/bin/env python3
"""Dark mode as the eye sees it: pictures as they are, everything else dark. And what an opened picture leaves behind. It does not test a real Kindle.

The pretended display does what was measured on the Kindle, see ui-trace.lua and kindle_screen.look().
INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-dark.py [part] [folder for pictures]
"""
import importlib.util, io, json, os, subprocess, time
from PIL import Image, ImageChops, ImageDraw
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *
spec = importlib.util.spec_from_file_location("test_files", HERE + "/test-files.py")
tf = importlib.util.module_from_spec(spec); spec.loader.exec_module(tf)
logs += [TMP + "/inktop-%s.log" % n for n in ("home", "gallery", "files", "dashboard", "system")]
PICS, WALLS = US + "/pictures", IK + "/wallpapers"
GREYS = (30, 90, 160, 215)                      # of a test picture, from left to right: none is the negative of another


def dark(on):
    write(T + "/prop.epdcMode", "Y8INV\n" if on else "Y8\n"); event("winmgr", "nightModeStateChanged")


def stripes(size=(800, 1000)):
    im = Image.new("L", size); d = ImageDraw.Draw(im); stripes.count += 1
    for n, v in enumerate(GREYS): d.rectangle((size[0] * n // 4, 0, size[0], size[1]), fill=v)
    im.putpixel((stripes.count, 0), 0)          # the Gallery shows the same picture only once
    return im


stripes.count = 0


def middle(starts):                             # where the free part is on the screen whose text starts so
    x, y = where(starts); return x, y + BAR


def right(x, y, w):                             # do the four greys of a test picture reach the eye, around this place?
    im = ks.look(); got = [im.getpixel((int(x - w / 2 + w * (n + 0.5) / 4), y)) for n in range(4)]
    return all(abs(a - b) <= 4 for a, b in zip(got, GREYS)), got


def page_is(on, *points):                       # a dark page, or a light one
    im = ks.look(); return all(im.getpixel(p) == (0 if on else 255) for p in points or [(8, 1330)])


def modes(what, look):                          # opened light, switched to dark and back, and looked at each time. look() returns whether it is right, and what was seen
    for on in (False, True, False):
        dark(on); time.sleep(1.6)
        good, got = look(); ok("%s, %s: %s" % (what, "dark" if on else "light", got), good)


def open_page(part, *words):
    p = tf.start(part, *words); time.sleep(0.4); return p


def shut(p):
    for q in processes("inktop-app-") + processes("app.sh"):
        try: os.kill(q, 9)
        except OSError: pass
    p.wait(5)


def settings(**values): write(IK + "/settings.conf", "".join("%s=%s\n" % v for v in values.items()))


# The home ------------------------------------------------------------------------------------------------------------------------
def home():
    for f in ("/trace", "/trace.drawn"): os.path.exists(T + f) and os.remove(T + f)
    subprocess.run(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    wait(lambda: os.path.exists(T + "/trace.drawn"), 8); ks.shrink(); time.sleep(0.4); app(AMAZON); time.sleep(1.4)


def off(): subprocess.run(["sh", IK + "/home/home.sh", "off"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)


def wallpapers():
    os.makedirs(WALLS, exist_ok=True); made = {}
    for name, grey in (("very light", 240), ("dark", 30)): made[name] = Image.new("L", (1072, 1448), grey)
    im = made["mostly light"] = Image.new("L", (1072, 1448), 230); d = ImageDraw.Draw(im)
    for x in range(0, 1072, 60): d.rectangle((x, 0, x + 11, 1448), fill=30)                    # a fifth of it is dark
    for name, im in made.items(): im.save(WALLS + "/" + name + ".png")
    return made


def letters(im, box=(56, BAR + 20, 460, 250)):  # which colour the clock has: black, white, and "with an edge" when the other one is there too
    h = im.crop(box).histogram(); black, white = sum(h[:6]), sum(h[250:])
    return ("black" if black > white else "white") + (" with an edge" if min(black, white) > 400 else "")


WANTED = {"very light": ("black", "black"), "mostly light": ("black with an edge", "white with an edge"), "dark": ("white", "white"), "": ("white with an edge", "black with an edge")}          # light mode, dark mode. Without a wallpaper most of it is the page, and the rest the letters


def part_home():
    papers = wallpapers(); report = "weather-partly-cloudy.svg\tPartly cloudy\t21\u00b0\t18\u00b0\t27\u00b0\t%d\n"; os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
    for name, (light, night) in WANTED.items():
        write(TMP + "/inktop-weather", report % (time.time() - 60)); settings(wallpaper=name and name + ".png", latitude=52.5, longitude=13.4); dark(False); home()
        def look():
            on, im = "INV" in read(T + "/prop.epdcMode"), ks.look(); wanted = night if on else light
            behind = [(x, y) for x in range(4, 1072, 37) for y in (BAR + 3, 420, 700, 1390, 1440)]
            wall = all(im.getpixel(p) == (papers[name].getpixel((p[0], p[1] - BAR)) if name else 0 if on else 255) for p in behind)
            back, border = im.getpixel((70, 850)), im.getpixel((57, 799)); fk.picture("eye-home-%s-%s" % (name or "none", "dark" if on else "light"))
            got = "wallpaper %s, tile %d with border %d, clock %s, weather %s" % ("right" if wall else "WRONG", back, border, letters(im), letters(im, (860, BAR + 20, 1016, 220)))
            return wall and (back, border) == ((0, 255) if on else (255, 0)) and letters(im) == wanted and letters(im, (860, BAR + 20, 1016, 220)) == wanted, got
        modes("home, wallpaper: %s" % (name or "none"), look); off()


def part_moments():                             # after everything that can happen to the home in dark mode it is the same page
    papers = wallpapers(); write(IK + "/apps/fails.app", "name=Fails\nicon=system.svg\norder=80\nrun=exit 7\n"); os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
    write(TMP + "/inktop-weather", "weather-clear.svg\tSunny\t21\u00b0\t18\u00b0\t27\u00b0\t%d\n" % time.time()); settings(wallpaper="dark.png", latitude=52.5, longitude=13.4); dark(True); home(); first = ks.look()
    ok("opened in dark mode: the wallpaper, a black tile, a white clock", first.getpixel((8, 700)) == 30 and first.getpixel((70, 850)) == 0 and letters(first) == "white")
    same = lambda what: ok(what, wait(lambda: ks.look().crop((0, BAR, 1072, 1448)).tobytes() == first.crop((0, BAR, 1072, 1448)).tobytes(), 4))
    lock(True); time.sleep(0.6); lock(False); time.sleep(1.2); same("after unlocking")
    w = cover(); time.sleep(0.6); app(BROWSER); time.sleep(0.3); app(AMAZON); gone(w); time.sleep(1.5); same("after closing an app")
    press("fails.app"); ok("a popup is dark", wait(lambda: popup_trace(), 4) and (time.sleep(0.8) or ks.look().getpixel((30, 480)) == 0)); fk.picture("eye-popup"); press_popup("Close"); time.sleep(0.8); same("after a popup")
    x, y = where("weather-"); ks.tap(x, y + BAR); time.sleep(0.8); im = ks.look(); box = ImageChops.difference(im, first).getbbox()
    ok("a small part drawn again changes nothing beside it: %s" % (box,), shows("Updated") and box and box[0] >= 572 and box[1] >= 101 and box[2] <= 1036 and box[3] <= 332); ks.tap(x, y + BAR); time.sleep(0.8); same("and back")
    dark(False); time.sleep(1.5); dark(True); time.sleep(1.5); same("switched twice"); w = cover(); time.sleep(0.4); dark(False); time.sleep(1.5); dark(True); time.sleep(1.5); gone(w); time.sleep(0.6); same("switched behind an app")
    settings(wallpaper="mostly light.png", latitude=52.5, longitude=13.4); subprocess.run("echo reload > %s/inktop-home/events" % TMP, shell=True); time.sleep(2.5); im = ks.look(); ok("another wallpaper", im.getpixel((20, 700)) == papers["mostly light"].getpixel((20, 600)))
    off()


# Pages with pictures -------------------------------------------------------------------------------------------------------------
def pictures(*names, size=(800, 1000)):
    os.makedirs(PICS, exist_ok=True)
    for n, name in enumerate(names):
        stripes(size).save(PICS + "/" + name + ".png"); os.utime(PICS + "/" + name + ".png", (time.time() - 60 * n,) * 2)


def opened(name): return wait(lambda: shows("picture ", name), 6) and (time.sleep(0.6) or True)


def part_gallery():
    pictures("a", "b", "c"); settings(); p = open_page("gallery"); wait(lambda: read(T + "/trace").count("|ready|") == 3, 6); time.sleep(0.5)
    modes("the list", lambda: (lambda r, on: (r[0] and page_is(on), r[1]))(right(*middle("photo|" + PICS + "/a.png"), 304), "INV" in read(T + "/prop.epdcMode")))
    press("photo|" + PICS + "/a.png", 0.6); ok("opened", opened("a.png")); fk.picture("eye-opened")
    modes("an opened picture", lambda: (lambda r, on: (r[0] and page_is(on), r[1]))(right(*middle("picture "), 800), "INV" in read(T + "/prop.epdcMode")))
    dark(True); time.sleep(1.2); press("Menu", 0.6); press("row|Rotate", 0.7); wait(lambda: shows("turned 0"), 5); time.sleep(0.4)
    x, y = middle("turned 0"); side = 800 * 960 // 1000; modes("Rotate's preview", lambda: right(x, y, side)); shut(p)


def part_find():
    def jpeg(im): b = io.BytesIO(); im.save(b, "JPEG", quality=95); return b.getvalue()
    def result(n): return dict(id="abc%03d" % n, url="http://walls.test/w/abc%03d" % n, purity="sfw", dimension_x=800, dimension_y=1000, file_size=300000, file_type="image/jpeg", path="http://walls.test/full/wallhaven-abc%03d.jpg" % n, thumbs=dict(original="http://walls.test/orig/abc%03d.jpg" % n))
    fk.serve(lambda path: (200, "application/json", json.dumps(dict(data=[result(n) for n in range(100, 103)], meta=dict(last_page=1)))) if "search" in path else (200, "image/jpeg", jpeg(stripes())), "walls.test")
    os.environ["INKTOP_TEST_WALLPAPERS"] = "http://walls.test/api/v1/search?purity=100"; settings(); p = open_page("gallery"); press("Find wallpapers", 0.7); wait(lambda: shows("key done"), 4); time.sleep(0.7)
    dark(True); time.sleep(1.4); ok("the keyboard is dark", page_is(True, (8, 1000), (8, 1430))); fk.picture("eye-keyboard"); tf.typing("hill"); press("key done", 0.4)
    ok("results", wait(lambda: read(T + "/trace").count(" ready") == 3, 12)); time.sleep(0.5); x, y = middle("result abc100"); modes("Find wallpapers, small", lambda: right(x, y, 304))
    press("result abc100", 0.6); wait(lambda: shows("found abc100"), 8); time.sleep(0.5); modes("Find wallpapers, opened", lambda: right(*middle("found abc100"), 800)); shut(p)


def part_files():
    pictures("a"); settings(); p = open_page("files", PICS); dark(True); time.sleep(1.2); ok("the list is dark", page_is(True)); im = ks.look(); x, y = middle("row|" + PICS + "/a.png")
    ok("its icons are white lines on black", im.crop((64, y - 32, 128, y + 32)).getextrema() == (0, 255) and im.crop((64, y - 32, 128, y + 32)).histogram()[0] > 1500)
    press("row|" + PICS + "/a.png", 0.6); ok("opened", opened("a.png")); modes("a picture in Files", lambda: right(*middle("picture "), 800)); shut(p)


def part_browser():
    b = io.BytesIO(); stripes((800, 300)).save(b, "PNG"); fk.serve(lambda path: (200, "image/png", b.getvalue()) if path == "/p.png" else (200, "text/html", "<h1>A picture</h1><p>Words.</p><img src='/p.png' width=800 height=300>"), "site.test")
    settings(); p = open_page("browser", "http://site.test/x"); wait(lambda: any(" true" in l[1] for l in trace() if l[1].startswith("img")), 8); time.sleep(0.5)
    modes("a picture in Browser", lambda: (lambda r, on: (r[0] and page_is(on), r[1]))(right(*middle("img "), 800), "INV" in read(T + "/prop.epdcMode"))); shut(p)


def part_previews():
    wallpapers(); settings(wallpaper="dark.png", latitude=52.5, longitude=13.4); p = open_page("system"); press("row|Clock", 0.6); wait(lambda: shows("clock|dial"), 4); time.sleep(1)
    modes("clock previews", lambda: (lambda im: ([im.getpixel((800, middle("clock|" + s)[1] + 60)) for s in ("bold", "classic", "dial", "dots")] == [30] * 4 and letters(im, (90, middle("clock|bold")[1] - 90, 560, middle("clock|bold")[1] + 30)) == "white" and page_is("INV" in read(T + "/prop.epdcMode")), "the wallpaper behind them is %d" % im.getpixel((800, middle("clock|bold")[1] + 60))))(ks.look())); shut(p)
    dark(False); p = open_page("dashboard"); wait(lambda: shows("dashboard "), 8); time.sleep(0.6)
    def look():
        time.sleep(2.5); im, on = ks.look(), "INV" in read(T + "/prop.epdcMode"); return abs(im.getpixel((536, 330)) - 30) < 3 and im.crop((230, 700, 840, 1100)).getextrema() == (0, 255) and im.crop((230, 700, 840, 1100)).histogram()[0 if on else 255] > 100000 and page_is(on), "wallpaper %d" % im.getpixel((536, 330))
    fk.picture("eye-dashboard"); modes("the dashboard's preview", look); shut(p)


# What an opened picture leaves behind --------------------------------------------------------------------------------------------
def counting():                                 # Amazon's program is the way to refresh here, because it can be counted, also what had been drawn before it
    write(IK + "/device.conf", read(IK + "/device.conf").replace("FULL_REFRESH=driver ", "FULL_REFRESH=eips ")); write(T + "/flashes", "")
    stub("eips", 'echo "$* $(wc -l < "%s/trace.drawn")" >> "%s/flashes"' % (T, T))


def flashes(): return read(T + "/flashes").splitlines()
def drawn(): return read(T + "/trace.drawn").splitlines()


def once(name, n, more=1):                      # after n of them, exactly so many more, the last one after the last drawing
    wait(lambda: len(flashes()) >= n + more, 5); time.sleep(1.7); got = len(flashes()) - n
    ok("%s: %s: %d" % (name, "one full refresh" if more else "none", got), got == more and (not more or flashes()[-1].split()[-1] == str(len(drawn())))); return len(flashes())


def leaving(part, on):                          # an opened picture, in the Gallery and in Files
    app_words, tap = (("gallery",), "photo|" + PICS + "/") if part == "gallery" else (("files", PICS), "row|" + PICS + "/"); every = part == "gallery"
    dark(on); what = "%s, %s: " % (part, "dark" if on else "light"); p = open_page(*app_words); time.sleep(1.5); before = ks.look(); page = 0 if on else 255; n = once(what + "it opens", 0, 0)
    def clean(name, grey, w=800, h=1000):       # the picture, and around it only the page: no bar, no words
        im = ks.look().crop((0, BAR, 1072, 1448 - 104)); x, y = (1072 - w) // 2, (1448 - BAR - 102 - h) // 2; im.paste(page, (x, y, x + w, y + h)); im.paste(page, (934, 0, 1034, 90)); inside = ks.look().getpixel((536, 700)); ok(what + name + ": the picture, the Home button and nothing else", im.getextrema() == (page, page) and inside == grey)
    whole = lambda n: "0 0 1072 %d" % (1448 - BAR) in drawn()[n:]
    press(tap + "1.png", 0.6); opened("1.png"); clean("opened", 60); n = once(what + "opening the first one", n, int(every))
    press("Next", 0.6); opened("2.png"); clean("Next", 120); n = once(what + "Next", n); press("Previous", 0.6); opened("1.png"); clean("Previous", 60); n = once(what + "Previous", n)
    m = len(drawn()); press("Back", 0.6); wait(lambda: shows(tap + "3.png"), 4); time.sleep(0.4); ok(what + "Back draws the whole page", whole(m)); n = once(what + "Back", n); ok(what + "and the list is as it was", ks.look().tobytes() == before.tobytes())
    press(tap + "1.png", 0.6); opened("1.png"); n = once(what + "opened again", n, int(every)); press("Next", 0.6); wait(lambda: shows("button\tNext"), 3); time.sleep(0.65); press("Next"); opened("3.png"); n = once(what + "Next twice, quickly", n)
    press("Menu", 0.6); wait(lambda: shows("row|Details"), 3); time.sleep(0.5); im = ks.look(); ok(what + "the menu has nothing of the picture", im.crop((0, BAR + 140, 1072, 1448)).histogram()[180] < 1000); n = once(what + "the menu", n, int(every))
    press("Back", 0.6); time.sleep(0.8)
    if every: opened("3.png"); n = once(what + "from the menu to the picture", n); press("Back", 0.6); wait(lambda: shows(tap + "3.png"), 4)
    n = once(what + "back to the list", n); press(tap + "1.png", 0.6); opened("1.png"); n = once(what + "opened once more", n, int(every)); press("Next", 0.6); wait(lambda: shows("picture ", "2.png"), 6); w = cover(); time.sleep(2)
    ok(what + "never over another app", len(flashes()) == n); gone(w); n = once(what + "when it has gone", n); shut(p)


def part_leave(part, night):
    counting(); settings(); os.makedirs(PICS)
    for n, grey in enumerate((60, 120, 180)): Image.new("L", (800, 1000), grey).save(PICS + "/%d.png" % (n + 1)); os.utime(PICS + "/%d.png" % (n + 1), (time.time() - 60 * n,) * 2)
    leaving(part, night)


def part_screens():                             # the other changes of screen in the Gallery, and what is none
    counting(); settings(); os.makedirs(PICS)
    for n in range(20): Image.new("L", (300 + n, 400), 40 + 8 * n).save(PICS + "/%02d.png" % n); os.utime(PICS + "/%02d.png" % n, (time.time() - n,) * 2)
    p = open_page("gallery"); wait(lambda: "|nil|" not in read(T + "/trace") and shows("|ready|"), 15); time.sleep(0.5); n = once("small pictures that arrive", 0, 0)
    press("Next", 0.7); n = once("another page of the list", n); press("Previous", 0.7); n = once("and back", n); press("Next", 0.7); time.sleep(0.65); press("Previous"); n = once("there and back, quickly", n)
    first = "photo|" + PICS + "/00.png"; press("Select", 0.7); press(first, 0.7); ok("a tick", wait(lambda: shows("1 selected"), 3)); n = once("Select and a tick", n, 0)
    press("Delete", 0.7); wait(lambda: shows("recycle"), 3); n = once("a question", n); press("Delete", 0.7); wait(lambda: shows("Deleted"), 6); n = once("its result", n); time.sleep(3.5); n = once("the message goes", n, 0)
    press("photo|" + PICS + "/01.png", 0.7); opened("01.png"); n = once("opened", n); press("Menu", 0.7); n = once("menu", n); press("row|Details", 0.7); n = once("details", n); press("Back", 0.7); n = once("back", n)
    press("row|Move", 0.7); n = once("Move or copy", n); press("row|" + PICS, 0.7) if shows("row|" + PICS) else None; n = once("a folder", n); press("Cancel", 0.7); n = once("Cancel", n); press("Back", 0.7); opened("01.png"); n = once("the picture", n)
    press("Back", 0.7); n = once("the list", n); press("Find wallpapers", 0.7); wait(lambda: shows("key done"), 3); n = once("Find wallpapers", n); tf.typing("ab"); n = once("typed letters", n, 0); press("key cancel", 0.7); once("Cancel", n); shut(p)


# Rotate --------------------------------------------------------------------------------------------------------------------------
def part_rotate(on):
    counting(); settings(); os.makedirs(PICS); page = 0 if on else 255; dark(on)
    for n, (name, size) in enumerate((("wide", (1200, 500)), ("tall", (500, 1200)))):
        im = Image.new("L", size, 90); ImageDraw.Draw(im).rectangle((0, 0, size[0], size[1] // 4), fill=160); im.save(PICS + "/" + name + ".png"); os.utime(PICS + "/" + name + ".png", (time.time() - 60 * n,) * 2)
    p = open_page("gallery"); time.sleep(1.5); listed = None
    def right_picture(name, quarters):          # where it has to be, and nothing but the page around it
        im = ks.look(); top, bottom = BAR + 133, 1448 - 104; area = im.crop((0, top, 1072, bottom)); w, h = (960, 400) if name == "wide" else (400, 960)
        if quarters % 2: w, h = h, w
        box = area.point(lambda v: 255 if 80 < v < 170 else 0).getbbox(); found = box and (box[2] - box[0], box[3] - box[1])
        rest = area.copy(); rest.paste(page, box or (0, 0, 1, 1)); ok("  %s, position %d: %s in its place, and only the page around it" % (name, quarters, found), found and abs(found[0] - w) <= 1 and abs(found[1] - h) <= 1 and rest.getextrema() == (page, page))
        middle_x, middle_y = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
        edge = [area.getpixel(q) for q in ((middle_x, box[1] + 20), (box[2] - 20, middle_y), (middle_x, box[3] - 20), (box[0] + 20, middle_y))]
        ok("  turned so", edge[quarters] == 160 and edge[(quarters + 2) % 4] == 90)
    for name in ("wide", "tall"):
        tap = "photo|" + PICS + "/" + name + ".png"; n = len(flashes()); press(tap, 0.7); opened(name); n = once(name + ": opened", n); press("Menu", 0.7); wait(lambda: shows("row|Rotate"), 3); n = once("menu", n); menu = ks.look()
        press("row|Rotate", 0.7); wait(lambda: shows("turned 0"), 5); n = once("Rotate opens", n); right_picture(name, 0)
        for q in (1, 2, 3, 0): press("Turn right", 0.7); wait(lambda: shows("turned %d" % q), 5); n = once("Turn right", n); right_picture(name, q)
        press("Turn left", 0.7); wait(lambda: shows("turned 3"), 5); n = once("Turn left", n); right_picture(name, 3)
        x, y = where("Turn right"); [(ks.tap(x, y + BAR), time.sleep(0.2)) for _ in range(3)]; time.sleep(1); wait(lambda: shows("turned"), 5); got = int(next(l[1] for l in trace() if l[1].startswith("turned")).split()[1]); n = once("quick taps", n); right_picture(name, got)
        fk.picture("eye-rotate-%s-%s" % (name, "dark" if on else "light")); press("Cancel", 0.7); wait(lambda: shows("row|Rotate"), 3); n = once("Cancel", n); ok("  the menu is exactly as before", ks.look().tobytes() == menu.tobytes())
        press("row|Rotate", 0.7); wait(lambda: shows("turned 0"), 5); n = once("Rotate again", n); press("Turn right", 0.7); wait(lambda: shows("turned 1"), 5); n = once("Turn right", n); m = len(drawn()); press("Save copy", 0.7)
        ok("Save copy", wait(lambda: shows("Saved as", name + " rotated"), 8)); n = once("Save copy, and the list", n); ok("  the list is drawn whole", "0 0 1072 %d" % (1448 - BAR) in drawn()[m:]); time.sleep(3.5)
        im = ks.look(); shut(p); p = open_page("gallery"); time.sleep(1.5); ok("  and is as the Gallery opens: nothing of Rotate", im.tobytes() == ks.look().tobytes())
    shut(p)


parts = {"screens": part_screens, "rotate": lambda: part_rotate(False), "rotate-dark": lambda: part_rotate(True), "home": part_home, "moments": part_moments, "gallery": part_gallery, "find": part_find, "files": part_files, "browser": part_browser, "previews": part_previews, "leave": lambda: part_leave("gallery", False), "leave-dark": lambda: part_leave("gallery", True), "leave-files": lambda: part_leave("files", False), "leave-files-dark": lambda: part_leave("files", True)}
if __name__ == "__main__":
    run_parts(parts, 6)                         # not all at once: beside the other tests taps would come late
