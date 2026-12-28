#!/usr/bin/env python3
"""Runs the home on a computer, in a nested screen, with stand-ins for the Kindle's commands. It does not test a real Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-home.py [part] [folder for pictures]
"""
import os, shutil, signal, subprocess, sys, time
from PIL import Image, ImageDraw
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

LOG = TMP + "/inktop-home.log"
logs.append(LOG)
fk.ONLY = "home"                               # it must work without the other parts


def home(what="open"):
    global opened_at
    if what == "open":
        opened_at = mark()
        for f in ("/trace", "/trace.drawn"):
            if os.path.exists(T + f):
                os.remove(T + f)
    subprocess.run(["sh", IK + "/home/home.sh", what], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)


def settings(**values):
    write(IK + "/settings.conf", "# test\n" + "".join("%s=%s\n" % v for v in values.items()))


def paper(name, colour, other=None):            # a wallpaper; other: the grey behind the clock
    im = Image.new("L", (1072, 1448), colour)
    if other is not None:
        ImageDraw.Draw(im).rectangle((0, 0, 1072, 380), fill=other)
    os.makedirs(IK + "/wallpapers", exist_ok=True)
    im.save(IK + "/wallpapers/" + name)


def opened():
    good = wait(lambda: since(opened_at, "home opens") and os.path.exists(T + "/trace.drawn"), 8)
    ks.shrink(); time.sleep(0.5)
    app(AMAZON)
    time.sleep(1.5)
    return good


def mark():
    return len(read(LOG))


def since(m, word):
    return word in read(LOG)[m:]


def at_rest():                                  # front.lua stays on guard for 5 s after it has come to the front
    lines = [l for l in read(LOG)[opened_at:].splitlines() if "in front to stay" in l]
    return bool(lines) and float(read("/proc/uptime").split()[0]) - float(lines[-1].split()[0]) > 5.5


def page_shows():                               # the tiles' area is not the black cover
    im = ks.look()
    return im.getpixel((30, 1400)) > 20 or im.getpixel((536, 600)) > 20


def drawn():
    return [tuple(map(int, l.split())) for l in read(T + "/trace.drawn").splitlines()]


def part_page():
    settings()
    home()
    ok("it opens without a wallpaper", opened())
    im = fk.picture("home-plain")
    ok("the page is white, with the home's own seven tiles", im.getpixel((20, 1300)) == 255 and sum(l[0] == "free" and ".app|" in l[1] for l in trace()) == 7)
    def edge(x, y):                             # a tile's border around this corner: 3 px, straight below the round corner
        return all(im.getpixel((x + n, y + 72)) < 40 for n in range(3)) and im.getpixel((x - 1, y + 72)) > 200 and im.getpixel((x + 3, y + 72)) > 200
    ok("third row from the left: Read at 56, 726, Terminal and Remote on the right, up to 1016", edge(56, 727) and edge(709, 727) and edge(872, 727) and im.getpixel((1015, 799)) < 40 and im.getpixel((1016, 799)) > 200)
    ok("and the fourth row: System, Settings, Kindle", edge(56, 890) and edge(219, 890) and edge(382, 890) and not edge(546, 890))
    ok("the order", [l[1].split("|")[1] for l in trace() if ".app|" in l[1]] == ["Read", "Browser", "Terminal", "Remote", "System", "Settings", "Kindle"])
    ok("without a place it offers to set one", shows("Set weather place") and not shows("weather-"))
    press("Set weather place"); ok("and that opens Inktop's page for it", wait(lambda: "opens Weather place" in read(LOG), 3))
    home("off"); ok("off ends everything it started", wait(lambda: not processes("inktop-home"), 5) and not os.path.exists(TMP + "/inktop-home"))
    ok("and its log is kept", "home ended" in read(IK + "/home.log"))


def seen(name=None):                            # the screen shows what the eye sees, in dark mode too: see ui-trace.lua
    im = ks.look()
    if name and fk.PICTURES:
        im.save(fk.PICTURES + "/" + name + ".png")
    return im


def dark(on):
    write(T + "/prop.epdcMode", "Y8INV\n" if on else "Y8\n"); event("winmgr", "nightModeStateChanged")


def greys(im, box=(40, 104, 540, 340)):         # the darkest and the lightest grey, behind and in the clock
    return im.crop(box).getextrema()


def part_paper():
    os.environ["INKTOP_TEST_SPEED"] = "20"      # a minute passes in 3 s
    paper("light.png", 200); settings(wallpaper="light.png"); home(); opened()
    im = fk.picture("home-light")
    ok("a light wallpaper is behind the page, with black letters and no box", abs(im.getpixel((20, 1300)) - 200) < 3 and greys(im)[0] < 5 and greys(im)[1] < 210)
    n = len(drawn()); time.sleep(4.5); new = drawn()[n:]
    ok("each minute only the clock's part is drawn: %s" % new, 1 <= len(new) <= 2 and all(a[2] <= 516 and a[3] <= 180 for a in new))
    ok("and nothing of the old time is left", ks.look().crop((40, 104, 540, 280)).getextrema()[1] < 210)
    ok("in front for more than 5 s, after which being covered is just another app", wait(at_rest, 12))
    w = cover(); time.sleep(0.6); n = len(drawn()); time.sleep(4)
    ok("covered, it draws nothing", len(drawn()) == n); gone(w); time.sleep(0.5)
    lock(True); time.sleep(0.4); n = len(drawn()); time.sleep(4)
    ok("locked, it draws nothing", len(drawn()) == n); lock(False)
    ok("and catches up when unlocked", wait(lambda: len(drawn()) > n, 2))
    koreader(True); time.sleep(0.4); n = len(drawn()); before = ks.look().tobytes(); time.sleep(4)
    ok("while a reader runs, it draws nothing", len(drawn()) == n and ks.look().tobytes() == before); koreader(False)
    ok("and catches up afterwards", wait(lambda: len(drawn()) > n, 4))
    del os.environ["INKTOP_TEST_SPEED"]; home("off")

    paper("dark.png", 200, 60); settings(wallpaper="dark.png"); home(); opened()
    im = fk.picture("home-dark-picture")
    ok("a picture that is dark behind the clock: white letters and no box", greys(im)[1] > 250 and abs(greys(im)[0] - 60) < 3)
    home("off")


def pictures_for_modes():
    paper("black.png", 0); paper("white.png", 255); paper("mixed.png", 230)
    im = Image.open(IK + "/wallpapers/mixed.png"); d = ImageDraw.Draw(im)
    for n in range(0, 2600, 90):
        d.line((n, 0, n - 1448, 1448), fill=30, width=36)
    im.save(IK + "/wallpapers/mixed.png")
    if os.path.exists(ROOT + "/wallpapers/ridges.png"):          # the owner's own, not in the repository
        shutil.copy(ROOT + "/wallpapers/ridges.png", IK + "/wallpapers/")
    return [f for f in ("ridges.png", "black.png", "white.png", "mixed.png") if os.path.exists(IK + "/wallpapers/" + f)] + [""]


def part_mode(first=0):                         # switching light and dark while the home is open, with every kind of picture
    os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
    for f in pictures_for_modes()[first::2]:
        settings(wallpaper=f); dark(False); home(); opened()
        light = ks.look(); name = f[:-4] or "none"; behind = [(x, y) for x in range(4, 1072, 37) for y in [BAR + 4, 380] + list(range(1375, 1448, 9))]          # where nothing stands on the wallpaper
        n = len(drawn()); dark(True); time.sleep(1.6); new = drawn()[n:]; im = seen("home-mode-" + name)
        ok("%s: dark mode draws the whole page once: %s" % (name, new), len(new) == 1 and new[0] == (0, 0, 1072, 1448 - BAR))
        if f:
            ok("%s: the wallpaper is pixel for pixel the same" % name, all(im.getpixel(p) == light.getpixel(p) for p in behind))
            box = (56, BAR, 1016, 326); ok("%s: and so are the clock and the weather" % name, im.crop(box).tobytes() == light.crop(box).tobytes())
        else: ok("without a wallpaper the page is black, the clock white", im.getpixel((20, 1300)) == 0 and greys(im) == (0, 255) and light.getpixel((20, 1300)) == 255)
        if name in ("black", "white"): ok("%s: the clock can be read" % name, greys(im) == (0, 255) and greys(light) == (0, 255))
        ok("%s: a tile is black with a white border" % name, im.getpixel((70, 850)) == 0 and im.getpixel((57, 799)) == 255)
        n = len(drawn()); dark(False); time.sleep(1.6); new = drawn()[n:]
        ok("%s: and back, once, to exactly the page from before" % name, len(new) == 1 and ks.look().crop((0, BAR, 1072, 1448)).tobytes() == light.crop((0, BAR, 1072, 1448)).tobytes())
        dark(True); time.sleep(1.6); switched = ks.look(); home("off"); home(); opened()
        ok("%s: opened in dark mode it is the same page" % name, ks.look().crop((0, BAR, 1072, 1448)).tobytes() == switched.crop((0, BAR, 1072, 1448)).tobytes()); home("off")
    if first: return
    # A mode that changed while something else was in front
    settings(); dark(False); home(); opened(); w = cover(); time.sleep(0.5); dark(True); time.sleep(1.5); gone(w); app(AMAZON); time.sleep(1.5)
    ok("changed behind another app: right once it is back", seen().getpixel((20, 1300)) == 0 and greys(seen())[1] == 255)
    w = cover(); time.sleep(0.5); n = len(drawn()); dark(False); time.sleep(1.5); gone(w); app(AMAZON); time.sleep(1.5); new = drawn()[n:]; ok("and back again, without a second drawing: %s" % new, seen().getpixel((20, 1300)) == 255 and len(new) == 1); home("off")
    # The setting says what the display does. Set for a display that leaves pictures alone, they are handed over as they are, and this display turns them round
    write(IK + "/device.conf", read(IK + "/device.conf").replace("DISPLAY_INVERTS_PICTURES=yes", "DISPLAY_INVERTS_PICTURES=no")); paper("dark.png", 60); settings(wallpaper="dark.png"); dark(True); home(); opened()
    ok("the other kind of display, by one line in device.conf", ks.look(memory=True).getpixel((20, 1300)) == 60); home("off"); dark(False)



def part_mode2():
    part_mode(1)


def part_minute():                              # a new time leaves nothing behind: the page after some minutes is the page that opens at that time
    if True:
        for on in (False, True):
            for f in [f for f in pictures_for_modes() if f in ("ridges.png", "mixed.png")]:
                os.environ.pop("INKTOP_TEST_TIME", None); os.environ["INKTOP_TEST_SPEED"] = "20"
                dark(on); settings(wallpaper=f); home(); opened(); time.sleep(3)
                keys, page = None, None
                while not keys or keys != [l[1] for l in trace() if l[1].startswith("clock ")]:              # not while a minute passes
                    keys, page = [l[1] for l in trace() if l[1].startswith("clock ")], ks.look(); time.sleep(0.2)
                keys = [l[1] for l in trace() if l[1].startswith("clock ")]; home("off"); del os.environ["INKTOP_TEST_SPEED"]
                now = next(k.split(" ")[2] for k in keys if ":" in k.split(" ")[2]); os.environ["INKTOP_TEST_TIME"] = time.strftime("%Y-%m-%d ") + now
                home(); opened()
                a, b = [i.crop((40, 104, 560, 340)).tobytes() for i in (page, ks.look())]
                ok("%s, %s: a new time leaves no trace of the old one, %s" % (f[:-4], "dark" if on else "light", now), a == b); home("off")


def part_broken():
    for name, what in (("nothing.png", None), ("broken.png", b"\x89PNG\r\n\x1a\nrubbish"), ("text.png", b"hello"), ("../../x.png", None)):
        if what:
            write(IK + "/wallpapers/" + name, what)
        settings(wallpaper=name); home(); opened()
        ok("wallpaper %s gives the plain page" % name, ks.look().getpixel((20, 1300)) == 255 and since(0, "plain page")); home("off")
    write(IK + "/wallpapers/huge.png", b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (30000).to_bytes(4, "big") * 2 + b"\x08\0\0\0\0" + b"\0" * 40)
    settings(wallpaper="huge.png"); home(); opened(); ok("and so does a huge one", ks.look().getpixel((20, 1300)) == 255); home("off")


def calls():
    return read(T + "/set")


def inverted(label):
    x, y = where(label)
    return ks.look().getpixel((x - 60, y + BAR)) < 40


def own_app(name, text):
    write(IK + "/apps/" + name, text)


def part_apps():
    settings()
    own_app("mine.app", "name=Mine\nicon=system.svg\norder=65\nrun=echo 'mine \"it'\\''s\"' >> %s/opened; sleep 30\n" % T)
    own_app("fails.app", "name=Fails\nicon=system.svg\norder=80\nrun=exit 7\n")
    own_app("silent.app", "name=Silent\nicon=system.svg\norder=90\nrun=sleep 1\n")
    own_app("absent.app", "name=Absent\nicon=system.svg\nneeds=/not/there\nrun=true\n")
    own_app("wrong1.app", "name=Wrong\nicon=system.svg\nrm -rf /\nrun=true\n")
    own_app("wrong2.app", "name=Wrong\nicon=../../etc/passwd\nrun=true\n")
    own_app("wrong3.app", "name=Wrong\nicon=none.svg\nrun=true\n")
    own_app("wrong4.app", "name=Wrong\nicon=bad.svg\nrun=true\n"); write(IK + "/icons/bad.svg", '<svg viewBox="0 0 120 120"><script d="M0 0"/></svg>')
    own_app("wrong5.app", "name=Wrong\nicon=system.svg\ncell=x\nrun=true\n")
    os.environ["INKTOP_PATIENCE"] = "3"
    home(); opened()
    ok("one file adds a tile", shows("mine.app"))
    ok("an app that is not there has no tile", not shows("Absent"))
    ok("files with a mistake are left out and logged", not shows("Wrong") and read(LOG).count("left out:") == 5)
    press("mine.app"); time.sleep(0.25)
    ok("a tap inverts the tile", inverted("mine.app"))
    ok("and runs its command", wait(lambda: 'mine "it\'s"' in read(T + "/opened"), 2))
    press("settings.app"); time.sleep(0.4)
    ok("further taps are ignored meanwhile", "settings" not in calls())
    w = cover(); time.sleep(0.6); gone(w); time.sleep(0.6)
    ok("once its window shows, the tile turns back", not inverted("mine.app"))
    press("fails.app")
    ok("a command that fails says so", wait(lambda: any("Fails did not open" in str(l) for l in popup_trace()), 3))
    fk.picture("home-popup"); press_popup("Close"); time.sleep(0.5)
    press("silent.app"); ok("so does an app that does not show", wait(lambda: any("Silent did not open" in str(l) for l in popup_trace()), 5)); press_popup("Close"); time.sleep(0.5)
    press("terminal.app"); ok("Terminal starts kTerm", wait(lambda: "kpm launch kterm" in read(T + "/opened"), 2)); w = cover(); time.sleep(.6); gone(w); time.sleep(.6)
    press("browser.app"); ok("Browser, without our browser: Amazon's", wait(lambda: "app://com.lab126.browser?view=https://lite.duckduckgo.com/lite/" in calls(), 2)); app(BROWSER); w = cover(); time.sleep(.6); app(AMAZON); wait(page_shows, 4); gone(w); time.sleep(2)
    write(IK + "/browser/browser.lua", 'os.execute("touch %s/ours; sleep 1")' % T); write(T + "/set"); press("browser.app"); ok("and with it: ours", wait(lambda: os.path.exists(T + "/ours"), 3) and calls() == ""); w = cover(); time.sleep(.6); gone(w); time.sleep(.6)
    press("settings.app"); ok("Settings opens Amazon's", wait(lambda: "app://com.lab126.booklet.settings" in calls(), 2)); app("com.lab126.booklet.settings"); w = cover(); time.sleep(.6); app(AMAZON); ok("and it comes back afterwards", wait(page_shows, 4)); gone(w); time.sleep(2)
    computer(True); time.sleep(0.4); press("terminal.app"); ok("nothing is started while a computer has the drive", wait(lambda: any("The drive is in use" in str(l) for l in popup_trace()), 3))
    press_popup("Close"); own_app("late.app", "name=Late\nicon=system.svg\nrun=true\n"); computer(False)
    ok("a new app file shows up after ejecting", wait(lambda: shows("late.app"), 5))
    time.sleep(1); press("kindle-home.app")
    ok("Kindle asks for Amazon's home", wait(lambda: "app://com.lab126.booklet.home" in calls(), 2))
    ok("and the home steps aside, but goes on", wait(lambda: not page_shows(), 3) and processes("home.lua") != [])
    ok("the app that was started goes on", processes("sleep 30") != []); home("off")


def part_read():                                # the tile Read, with both readers, one of them and none
    VERSO = US + "/verso/verso.sh"
    def reads(what, expect):
        write(T + "/opened"); home(); opened(); press("read.app")
        ok(what, wait(lambda: expect in read(T + "/opened"), 3) and read(T + "/opened").count("\n") == 1)
        koreader(True); ok("  and it counts as open, though it has no window", wait(lambda: "is in front, without a window" in read(LOG)[opened_at:], 3)); koreader(False); time.sleep(0.5)
        home("off")
    settings(); reads("KOReader alone: Read starts it with --asap", "koreader --asap")
    settings(reader="verso"); reads("Verso is chosen but not there: KOReader opens", "koreader --asap")
    write(VERSO, '#!/bin/sh\necho "verso $*" >> "%s/opened"\n' % T, 0o755)
    reads("Verso is chosen and there", "verso ")
    settings(); reads("both and no choice: KOReader", "koreader --asap")
    settings(reader="rubbish"); reads("a choice that means nothing: KOReader", "koreader --asap")
    os.remove(US + "/koreader/koreader.sh")
    settings(reader="koreader"); reads("KOReader is chosen but gone: Verso opens", "verso ")
    os.remove(VERSO); home(); opened(); ok("without a reader there is no tile", not shows("read.app")); home("off")


def part_many():
    settings()
    for n in range(70):
        own_app("x%02d.app" % n, "name=Quick %d\nicon=system.svg\norder=1\nrun=true\n" % n)
    home(); opened()
    tiles = lambda: [l[1] for l in trace() if ".app|" in l[1]]
    im = fk.picture("home-many")
    ok("36 tiles on a page, and a button for the next: %d" % len(tiles()), len(tiles()) == 36 and shows("page 1"))
    press("page 1"); time.sleep(0.4); ok("the next page", len(tiles()) == 36 and shows("page 2")); press("page 2"); time.sleep(0.4); ok("the last page", len(tiles()) == 5)
    press("page 3"); time.sleep(0.5); ok("and around to the first", shows("page 1"))
    names = [t.split(".")[0] for t in tiles() if t.startswith("x")]
    page = processes("home.lua")[0]
    used = lambda: int(read("/proc/%d/status" % page).split("VmRSS:")[1].split()[0])
    def go(n):
        press(names[n % 6] + ".app"); time.sleep(0.25); w = cover(); time.sleep(0.2); gone(w); time.sleep(0.45)
    for n in range(46):                         # measured over 170: it grows by up to 1 MB in the first 40, and then not at all
        go(n)
    kb = [used()]
    for n in range(40):
        go(n)
        if n % 10 == 9: kb.append(used())
    before, after = kb[0], kb[-1]
    ok("while opening 40 more apps the memory has not grown: %s kB" % kb, after - before < 200)
    ok("and all 86 were opened", read(LOG).count("opens Quick") == 86)
    home("off")


ANSWER = '{"latitude":52.5,"current_units":{"temperature_2m":"C"},"current":{"time":"2026-12-27T00:15","interval":900,"temperature_2m":%s,"weather_code":%s,"is_day":%s},"daily_units":{"time":"iso8601"},"daily":{"time":["2026-12-27"],"temperature_2m_max":[27.4],"temperature_2m_min":[17.6]}}'


def part_weather():
    from PIL import ImageChops
    os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"                  # the clock stands still, so that what is drawn is the weather. Its age counts real time
    KEPT = TMP + "/inktop-weather"
    PLACE = dict(latitude="52.5234", longitude="-13.4055")
    stub("curl", 'echo "$*" >> "%s/asked"; for a; do [ "$last" = -o ] && o="$a"; last="$a"; done; [ -f "%s/slow" ] && sleep 2; [ -f "%s/answer" ] || exit 6; cp "%s/answer" "$o"' % (T, T, T, T))
    asked = lambda: read(T + "/asked").count("\n")
    now = lambda: next((l[1] for l in trace() if l[1].startswith("weather-")), "")
    write(T + "/answer", ANSWER % (23.6, 0, 1))
    settings(**PLACE); home(); opened()
    ok("the weather shows, without its time", wait(lambda: shows("weather-clear.svg|Sunny|24\u00b0|18\u00b0|27\u00b0||"), 5)); time.sleep(0.4)
    im = fk.picture("home-weather"); fixed = im.crop((0, BAR, 560, 1448)).tobytes(), im.crop((560, 380, 1072, 1448)).tobytes()
    line = read(T + "/asked")
    ok("the place is rounded, over a secure connection, with a time limit", "latitude=52.5&longitude=-13.4&" in line and "https://api.open-meteo.com/" in line and "--max-time 10" in line)
    ok("certificates are checked", " -k" not in line and "insecure" not in line)
    ok("asked once", asked() == 1)
    n = len(drawn()); press("weather-"); time.sleep(0.6); new = drawn()[n:]
    ok("a tap shows the time of the update", "|Updated " in now()); fk.picture("home-weather-tapped")
    ok("only the weather's part is drawn, once: %s" % new, len(new) == 1 and new[0][0] >= 560 and new[0][1] + BAR >= 100 and new[0][1] + new[0][3] + BAR <= 356)
    before, im = im, ks.look(); box = ImageChops.difference(before, im).getbbox(); ok("the degrees, the picture and the words are as they were, only the line below them is new: %s" % (box,), box[1] > 275 and box[3] - box[1] < 30 and box[0] > 560)
    ok("the clock and the tiles have not moved", fixed == (im.crop((0, BAR, 560, 1448)).tobytes(), im.crop((560, 380, 1072, 1448)).tobytes()))
    ok("and it is black on white, not turned around", im.crop((600, 126, 1016, 332)).getextrema() == (0, 255) and sum(v < 128 for v in im.crop((600, 126, 1016, 332)).getdata()) < 25000)
    ok("fresh weather is not asked for again", asked() == 1)
    press("weather-", 0.6); time.sleep(0.5); ok("the next tap hides it", now().split("|")[5] == "")
    press("weather-", 0.6); time.sleep(0.5); w = cover(); time.sleep(0.5); gone(w); time.sleep(0.6); ok("leaving the home hides it too", now().split("|")[5] == "")
    home("off"); home(); opened(); ok("the last answer is kept, and not asked for again within the hour", shows("Sunny|24") and asked() == 1); home("off")

    def aged(seconds, words="weather-snow.svg\tSnow\t-3\u00b0\t-7\u00b0\t0\u00b0"):
        write(KEPT, "%s\t%d\n" % (words, time.time() - seconds))
    aged(29 * 60); home(); opened(); press("weather-"); time.sleep(0.8); ok("29 minutes old: a tap does not ask", asked() == 1); home("off")
    write(T + "/slow"); aged(31 * 60); home(); opened(); ok("31 minutes old: shown as it is", now().split("|")[5] == "" and asked() == 1)
    n = len(drawn()); press("weather-"); time.sleep(0.7); ok("a tap asks, and shows the old time meanwhile", asked() == 2 and "Snow|" in now() and "|Updated " in now())
    ok("the new weather comes in its place, still with its time", wait(lambda: "Sunny|24" in now(), 4) and "|Updated " in now()); time.sleep(0.4)
    new = drawn()[n:]; ok("without drawing anything else: %s" % new, len(new) == 2 and all(a[0] >= 560 and a[3] <= 230 for a in new))
    press("weather-", 0.6); time.sleep(0.5); press("weather-", 0.6); time.sleep(0.5); ok("the next taps do not ask again", asked() == 2); home("off")
    aged(61 * 60); home(); opened(); ok("over an hour old: asked for by itself, and the time stays hidden", wait(lambda: "Sunny|24" in now(), 5) and asked() == 3 and now().split("|")[5] == ""); home("off"); os.remove(T + "/slow")

    write(T + "/prop.cmState", "NA\n"); n = asked()
    aged(2 * 3600); home(); opened()
    ok("without Wi-Fi the old answer stays, and nothing is asked", shows("Snow|-3") and asked() == n and now().split("|")[5] == ""); press("weather-"); time.sleep(0.6); ok("also after a tap", asked() == n and "|Updated " in now()); home("off")
    at = time.strftime("%H:%M", time.localtime(time.time() - 4 * 3600)); aged(4 * 3600); home(); opened()
    ok("4 hours old: it says from when, without a tap", "|from %s|" % at in now()); fk.picture("home-weather-old"); press("weather-"); time.sleep(0.6); ok("and after a tap when it was updated", "|Updated %s|" % at in now()); home("off")
    aged(13 * 3600); home(); opened(); ok("13 hours old: gone, and it says so", not shows("weather-") and shows("No new weather")); fk.picture("home-weather-none"); home("off")

    for word in ("Partly cloudy", "Drizzle"):   # the widest words and numbers
        for mode in (False, True):
            dark(mode); aged(60, "weather-partly-cloudy.svg\t%s\t-18\u00b0\t-28\u00b0\t-17\u00b0" % word); home(); opened()
            for state in ("first", "tapped"):
                im = ks.look() if not mode else seen().point(lambda v: 255 - v)          # there is no wallpaper here: white on black, turned round to measure it
                part = im.crop((540, BAR, 1072, 390)); used = part.point(lambda v: 255 if v < 100 else 0).getbbox()
                fk.PICTURES and im.save("%s/home-weather-%s-%s-%s.png" % (fk.PICTURES, word[:6], state, mode))
                ok("%s, %s, %s: not cut, from %d to %d" % (word, state, "dark" if mode else "light", used[0] + 540, used[2] + 540), used[0] + 540 > 575 and 1006 <= used[2] + 540 <= 1017)
                if state == "":
                    press("weather-"); time.sleep(0.7)
            home("off")
    dark(False); write(T + "/prop.cmState", "CONNECTED\n")
    for bad in ("", "<html>login</html>", ANSWER % (23.6, 44, 1), ANSWER % (2360, 0, 1), ANSWER % ('"x"', 0, 1), '{"current":{},"daily":{}}'):
        aged(2 * 3600); write(T + "/answer", bad); home(); opened()
        ok("a broken answer changes nothing: %r" % bad[:12], shows("Snow|-3") and since(opened_at, "not understood")); home("off")
    aged(2 * 3600); os.remove(T + "/answer"); n = asked(); home(); opened(); time.sleep(1); ok("no answer changes nothing", shows("Snow|-3") and asked() == n + 1)
    home("off")
    write(T + "/answer", ANSWER % (5, 53, 0)); aged(2 * 3600); home(); opened(); ok("drizzle uses the rain picture", wait(lambda: shows("weather-rain.svg|Drizzle|5"), 4)); home("off")


def screen(*words, name="system", first=None, tile=None):  # opens one of Inktop's own screens from the outside
    for f in ("/trace", "/trace.drawn"):
        if os.path.exists(T + f):
            os.remove(T + f)
    if tile:                                    # tapped on the home, which then stays behind it
        settled(); ks.tap(*at(*tile)); p = None
    else: p = subprocess.Popen(["sh", IK + "/app.sh", name] + list(words), stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    ok("it opens", wait(lambda: os.path.exists(T + "/trace.drawn") and shows(first or "head "), 6)); ks.shrink(); time.sleep(0.6)
    return p


def conf(name):
    return next((l.split("=", 1)[1] for l in read(IK + "/settings.conf").splitlines() if l.startswith(name + "=")), None)


def row(label):                                 # a row of System, on whichever of its pages
    time.sleep(0.8); settled()
    if not there("row|" + label, False): press("Next" if there("Next", True) else "Previous"); wait(lambda: there("row|" + label, False), 3); settled()
    press("row|" + label)


def part_system():
    logs.append(TMP + "/inktop-system.log")
    write(IK + "/dashboard/dashboard.lua", ""); write(IK + "/saved/saved.lua", "")
    settings(takeover="off"); p = screen(); fk.picture("system")
    df = subprocess.run(["df", "-k", US], capture_output=True, text=True).stdout.split("\n")[1].split()
    ok("battery, free memory and free space on top", shows("Battery|87%|", "Free memory|210 MB|of 490 MB", "Free space|"))
    ok("space as df says", abs(float(read(T + "/trace").split("Free space|")[1].split()[0]) - int(df[3]) / 1048576) < 1)      # other programs write meanwhile
    rows = [l[1].split("|")[1] for l in trace() if l[1].startswith("row|")]; press("Next", 0.7); wait(lambda: shows("row|About"), 3); rows += [l[1].split("|")[1] for l in trace() if l[1].startswith("row|")]; press("Previous", 0.7); wait(lambda: shows("row|Clock"), 3)
    ok("the rows, without Reader while there is only one: %s" % rows, rows == ["Clock", "Weather place", "Dashboard", "Commands", "Screenshot in 5 seconds", "Screen layout", "Reset screen layout", "Fast keys", "About Inktop"])
    ok("nothing about dark mode or a takeover", "ark" not in read(T + "/trace") and "ake" not in read(T + "/trace"))
    write(T + "/prop.isCharging", "1\n"); press("Refresh", 0.8); ok("Refresh reads again", wait(lambda: shows("87%|charging"), 3))
    computer(True); press("Refresh", 0.8); ok("the drive is left alone while a computer has it", wait(lambda: shows("a computer has it"), 3)); computer(False)
    row("About"); ok("About: version, Wi-Fi, the largest programs and the credits", wait(lambda: shows("Version ", "Test network", "Largest programs", "Open-Meteo.com, CC BY 4.0", "GeoNames", "DM Serif Display"), 3)); time.sleep(0.3); fk.picture("about")
    ends = max(float(l[3]) for l in trace() if l[0] == "free"); ok("everything fits above the footer", ends < 1448 - BAR - 102 - 60)
    write(T + "/prop.cmState", "NA\n"); press("Refresh", 0.8); ok("without Wi-Fi it says so", wait(lambda: shows("Not connected"), 3)); press("Back", 0.8)
    ok("Back leads to System", wait(lambda: shows("row|", "Battery"), 3)); press("Close", 0.8); ok("Close closes it", wait(lambda: not processes("system.lua"), 3)); p.wait(3)

    write(US + "/verso/verso.sh", "#!/bin/sh\n", 0o755); home(); opened(); screen(tile=(4, 1))        # with the home behind it
    ok("with both readers there is a row for them", shows("Reader|KOReader")); press("row|Reader"); ok("a tap changes to Verso", wait(lambda: shows("Reader|Verso", "Read now opens Verso"), 3) and conf("reader") == "verso" and conf("takeover") == "off")
    row("Reader"); ok("and back", wait(lambda: conf("reader") == "koreader", 3)); computer(True); time.sleep(0.3); row("Reader"); ok("nothing is written while a computer has the drive", wait(lambda: shows("Not saved"), 3) and conf("reader") == "koreader"); computer(False)
    write(IK + "/settings.conf", read(IK + "/settings.conf") + "cells=read:1.1 system:2.2\n"); time.sleep(0.3)
    row("Reset"); ok("Reset screen layout asks first", wait(lambda: shows("Reset screen layout?"), 3)); time.sleep(0.5); fk.picture("reset"); press("Cancel", 0.6); ok("Cancel changes nothing", wait(lambda: shows("row|Reset"), 3) and conf("cells") is not None)
    m = mark(); row("Reset"); wait(lambda: shows("Reset screen layout?"), 3); press("Reset", 0.8, exact=True); ok("Reset does, and the home hears of it", wait(lambda: conf("cells") is None and since(m, "reload"), 3) and conf("reader") == "koreader")
    press("Close", 0.8); wait(lambda: not processes("system.lua"), 3); time.sleep(0.5); app(AMAZON); home(); time.sleep(1); ok("the tiles are back in their first places", cell_of("read") == (3, 1) and cell_of("system") == (4, 1)); home("off")

    write(T + "/root/etc/prettyversion.txt", "Kindle 5.99 (1 2)\n"); os.path.exists(T + "/trace.drawn") and os.remove(T + "/trace.drawn")
    subprocess.Popen(["sh", IK + "/app.sh", "system"], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL); ok("another firmware: it only says so", wait(lambda: shows("Not tested here"), 5)); ks.shrink(); press("Close", 0.8)
    time.sleep(0.5); os.remove(T + "/trace.drawn"); subprocess.Popen(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL)
    ok("the home too", wait(lambda: os.path.exists(T + "/trace.drawn"), 4) and shows("Not tested here") and not processes("home.lua"))


DOTS = {"0": 16, "1": 10, "2": 14, "3": 14, "5": 17, "9": 16, ":": 2}
TIMES = ("00:00", "11:11", "12:00", "23:59")



def part_screenshot():                          # the Kindle's own program is a stand-in that writes what the screen shows
    logs.append(TMP + "/inktop-system.log"); shots = lambda: sorted(f for f in os.listdir(US) if "screenshot" in f); problem = TMP + "/inktop-screenshot/problem"; marks = T + "/shots"
    write(T + "/root/usr/sbin/screenshot", '#!/bin/sh\necho "$*" >> "%s"\n[ -e "%s/broken" ] || echo picture > "$2"\n' % (marks, T), 0o755)
    p = screen(); row("Screenshot"); ok("System closes", wait(lambda: not processes("system.lua"), 4)); start = time.time(); app(BROWSER); time.sleep(3.2); ok("not yet", not shots()); ok("after 5 seconds it is there, over another app", wait(lambda: shots(), 4) and 4 < time.time() - start < 7 and read(US + "/" + shots()[0]) == "picture\n" and read(marks).startswith("-f ")); print("     " + str(shots())); ok("with a name that the Gallery shows, and nothing half-done", len(shots()) == 1 and __import__("re").fullmatch(r"screenshot_[\d_-]+\.png", shots()[0])); os.remove(US + "/" + shots()[0])
    screen(); row("Screenshot"); wait(lambda: not processes("system.lua"), 4); time.sleep(1); screen(); row("Screenshot"); wait(lambda: not processes("system.lua"), 4); time.sleep(6.5); ok("a second tap starts it again, never two", len(shots()) == 1 and len(read(marks).splitlines()) == 2); os.remove(US + "/" + shots()[0])
    def refused(what, words, before, after=lambda: None):
        screen(); row("Screenshot"); wait(lambda: not processes("system.lua"), 4); before(); wait(lambda: os.path.exists(problem), 8); after(); time.sleep(0.3); ok(what + ": nothing is saved", not shots()); screen(); ok("  and System says so", shows("message No screenshot: " + words, "head System")); fk.picture("screenshot-refused"); press("Close", 0.8); wait(lambda: not processes("system.lua"), 4)
    refused("locked", "the Kindle was locked", lambda: lock(True), lambda: lock(False)); refused("a computer has the drive", "a computer had the drive", lambda: computer(True), lambda: computer(False)); refused("the program fails", "the Kindle's own program", lambda: write(T + "/broken"), lambda: os.remove(T + "/broken"))
    screen(); ok("said only once", not shows("No screenshot")); row("Fast keys"); ok("Fast keys: on test", wait(lambda: conf("fast_keys") == "yes" and shows("Fast keys|On test"), 3)); row("Fast keys"); ok("and off", wait(lambda: conf("fast_keys") == "no" and shows("Fast keys|Off"), 3)); press("Close", 0.8)


def part_icon():                                # the Gallery's drawing, a frame on a nail: one file for the tile and for the title of its pages
    from PIL import ImageChops
    ours = [os.path.join(d, f) for d, _, fs in os.walk(ROOT) for f in fs if f.startswith("gallery") and f.endswith(".svg") and "/.git" not in d]; ok("there is one drawing: %s" % [os.path.relpath(o, ROOT) for o in ours], len(ours) == 1 and read(ours[0]) == read(IK + "/icons/gallery.svg"))
    shutil.copytree(ROOT + "/kindle/inktop/gallery", IK + "/gallery", dirs_exist_ok=True); write(IK + "/apps/gallery.app", read(ROOT + "/kindle/inktop/apps/gallery.app").replace("/mnt/us", US))
    settings(); home(); opened(); cell = cell_of("gallery"); x, y = at(*cell); box = (x - 50, y - 58, x + 50, y + 22); look = lambda: ks.look().crop(box); same = lambda a, b: ImageChops.difference(a, b).point(lambda v: 255 if v > 90 else 0).getbbox() is None; turned = lambda im: im.point(lambda v: 255 - v)
    light = look(); ink = sum(v < 100 for v in light.getdata()); ok("in the tile, light: %d dark pixels" % ink, 500 < ink < 4000); ks.finger(x, y, 1); time.sleep(0.05); tapped = look(); ks.move(x, y - 330); ks.finger(x, y - 330, 0); time.sleep(0.5); ok("tapped: the other way round", same(tapped, turned(light))); dark(True); time.sleep(1.8); night = look(); ok("dark: the other way round too", same(night, turned(light))); dark(False); time.sleep(1.8); home("off")
    if fk.PICTURES: [i.resize((400, 320)).save("%s/icon-%s.png" % (fk.PICTURES, n)) for n, i in (("light", light), ("tapped", tapped), ("dark", night))]


def spots(im):                                  # how many separate black spots
    im = im.point(lambda v: 0 if v < 100 else 255); n = 0
    while True:
        box = im.point(lambda v: 255 - v).getbbox()
        if not box:
            return n
        x = next(x for x in range(box[0], box[2]) if im.getpixel((x, box[1])) == 0)
        ImageDraw.floodfill(im, (x, box[1]), 255, thresh=0); n += 1


def serif(text):                                # what Classic has to look like, drawn by another program from the same file
    from PIL import ImageFont
    f = ImageFont.truetype(ROOT + "/kindle/inktop/fonts/DMSerifDisplay-Regular.ttf", 168); im = Image.new("L", (520, 200), 255); d = ImageDraw.Draw(im); x = 8
    for c in text:
        d.text((x, 160), c, font=f, fill=0, anchor="ls"); x += f.getlength(c) - 2
    return im


def same_shape(a, b):                           # how much of the black of two pictures is shared, 1 for all
    a, b = [i.point(lambda v: 1 if v < 128 else 0) for i in (a, b)]
    a, b = [i.crop(i.getbbox()) for i in (a, b)]
    if abs(a.width - b.width) > 3 or abs(a.height - b.height) > 3: return 0
    size = (min(a.width, b.width), min(a.height, b.height)); a, b = a.crop((0, 0) + size).getdata(), b.crop((0, 0) + size).getdata()
    return sum(x & y for x, y in zip(a, b)) / max(1, sum(x | y for x, y in zip(a, b)))


def right_clock(style, clock, field):           # field: 508 x 232 pixels, black on white, the clock's own corner at 8, 0
    import math
    top = field.crop((0, 0, 516, 178))
    if style == "dots": return spots(top) == sum(DOTS[c] for c in clock)
    if style == "classic": return same_shape(top, serif(clock)) > 0.9
    if style == "dial":
        h, m = map(int, clock.split(":")); at = lambda turn, far: field.getpixel((round(118 + far * math.sin(turn * 2 * math.pi)), round(116 - far * math.cos(turn * 2 * math.pi)))) < 100
        hour, minute = (h % 12 + m / 60) / 12, m / 60
        return at(hour, 45) and at(minute, 74) and at(0, 100) and at(1 / 12, 105) and not at(0.5, 60) and not at(1 / 24, 100)
    return same_shape(top, serif(clock)) < 0.8 and top.point(lambda v: 255 - v).getbbox()[3] < 178 and spots(top) == 6


INK = {"dots": 32, "dial": 6}                   # where the dots and the dial start in their field; the letters are compared by their shape


def clock_field(im, style, bar=BAR, x=48, most=332):          # black on white. Also: the digits start 24 px below the status bar. The highest digits reach a little higher than an "11"
    top = next((y for y in range(bar + 11, bar + 60) if min(im.crop((x, y, x + 516, y + 1)).getdata()) < 100), 0) - bar
    if not 23 <= top <= 28: print("     the digits start %d px below the status bar" % top)
    y = bar + 24 - INK.get(style, 30)
    im = im.crop((x, y, x + 516, y + 232)); bar + 10 >= y and ImageDraw.Draw(im).rectangle((0, 0, 516, bar + 10 - y), fill=im.getpixel((2, 60)))
    return im if 23 <= top <= 28 else Image.new("L", im.size, 255)


def tell(line):
    with open(TMP + "/inktop-home/events", "r+b", buffering=0) as f:
        f.write(line.encode() + b"\n")


def drawn_black(on): return ks.look().point(lambda v: 255 - v) if on else ks.look()          # dark mode, turned round to measure it


def part_clock():                               # the four clocks on the home, all in one run of it
    from PIL import ImageChops
    os.environ["INKTOP_TEST_CLOCK"] = T + "/now"; write(T + "/now", "2026-09-30 00:00")
    settings(); home(); opened(); rest = None
    for on in (False, True):
        dark(on); time.sleep(1.8)
        for style in ("bold", "dots", "dial", "classic"):
            good, off, rest = [], [], None                                      # the weather's line stands beside the clock and moves with the style, not with the time
            for clock in TIMES:
                write(T + "/now", "2026-09-30 " + clock); write(IK + "/settings.conf", "clock_style=%s\n" % style); tell("reload")
                wait(lambda: any(l[1].startswith("clock " + style) and clock in l[1] for l in trace()), 3); time.sleep(0.25); wait(lambda: right_clock(style, clock, clock_field(drawn_black(on), style)), 2)       # drawn, however busy this computer is
                im = drawn_black(on); field = clock_field(im, style)
                fk.PICTURES and (seen() if on else im).crop((0, BAR, 1072, 420)).save("%s/clock-%s-%s-%s.png" % (fk.PICTURES, style, clock.replace(":", ""), on))
                if not right_clock(style, clock, field): off.append(clock)
                other = im.copy(); ImageDraw.Draw(other).rectangle((48, 100, 563, 360), fill=255); rest = rest or other
                box = field.point(lambda v: 255 - v).getbbox()
                if ImageChops.difference(other, rest).getbbox() or box[0] < 4 or box[2] > 512: off.append(clock + " moved something: %s" % (box,))
            ok("%s, %s: right at %s, and nothing else moves %s" % (style, "dark" if on else "light", ", ".join(TIMES), off), not off)
    dark(False); time.sleep(1.8)
    write(IK + "/settings.conf", "clock_style=round\n"); tell("reload"); time.sleep(0.6); ok("an unknown word means Bold", right_clock("bold", "23:59", clock_field(ks.look(), "bold"))); home("off")
    font = IK + "/fonts/DMSerifDisplay-Regular.ttf"
    for what, change in (("missing", lambda: os.remove(font)), ("another font", lambda: shutil.copy(next(os.path.join(d, f) for d, _, fs in os.walk("/usr/share/fonts") for f in fs if f.endswith(".ttf")), font)), ("rubbish", lambda: write(font, b"no font at all"))):
        change(); settings(clock_style="classic"); home(); opened()
        ok("Classic with its font %s: Bold is drawn, and the log says why" % what, right_clock("bold", "23:59", clock_field(ks.look(), "bold")) and "is drawn as Bold" in read(LOG)[opened_at:]); home("off")


def part_clock_page():
    os.environ["INKTOP_TEST_CLOCK"] = T + "/now"; write(T + "/now", "2026-09-30 11:11"); paper("light.png", 210); settings(wallpaper="light.png"); home(); opened(); screen(tile=(4, 1))
    press("row|Clock"); ok("the page opens", wait(lambda: shows("clock|bold", "clock|classic"), 3)); time.sleep(0.8)
    def previews():
        im = ks.look(); return {l[1].split("|")[1]: clock_field(im.point(lambda v: 255 if v > 120 else v), l[1].split("|")[1], int(float(l[3])) - 128 + BAR, 72) for l in trace() if l[1].startswith("clock|")}
    def chosen(): return [l[1].split("|")[1] for l in trace() if l[1].startswith("clock|") and "|chosen|" in l[1]]
    ok("Bold is chosen without a choice", chosen() == ["bold"]); sizes = [float(l[3]) for l in trace() if l[1].startswith("clock|")]
    ok("four previews, one below the other, above the footer", len(sizes) == 4 and all(b - a >= 256 for a, b in zip(sizes, sizes[1:])) and sizes[-1] + 128 < 1448 - BAR - 102)
    for on in (False, True):
        dark(on); time.sleep(1.8)
        for clock in TIMES:
            write(T + "/now", "2026-09-30 " + clock); event("winmgr", "nightModeStateChanged"); wait(lambda: shows("|" + clock + "|"), 3); time.sleep(0.4)
            wrong = [s for s, im in previews().items() if not right_clock(s, clock, im)]
            ok("%s, %s: all four are right %s" % ("dark" if on else "light", clock, wrong), not wrong)
        fk.PICTURES and (seen() if on else ks.look()).save("%s/clock-page-%s.png" % (fk.PICTURES, "dark" if on else "light"))
    dark(False); time.sleep(1.8); event("winmgr", "nightModeStateChanged"); wait(lambda: shows("clock|dots"), 3)          # the home behind it has written its own trace meanwhile
    for style in ("dots", "dial", "classic", "bold", "dots"):
        m = mark(); press("clock|" + style, 0.6); ok("a tap chooses %s: saved at once, marked, and the home hears of it" % style, wait(lambda: conf("clock_style") == style and chosen() == [style] and since(m, "reload"), 3))
    computer(True); time.sleep(0.3); press("clock|dial", 0.6); ok("not while a computer has the drive", wait(lambda: shows("Not saved"), 3) and conf("clock_style") == "dots" and chosen() == ["dots"]); computer(False)
    press("Back", 0.6); ok("Back leads to System", wait(lambda: shows("row|Clock|Clock|Dots"), 3)); press("Close", 0.6); wait(lambda: not processes("system.lua"), 3); time.sleep(0.5)
    ok("and the home shows it", any(l[1].startswith("clock dots") for l in trace()) or (home() or wait(lambda: any(l[1].startswith("clock dots") for l in trace()), 3))); home("off")
    os.remove(IK + "/wallpapers/light.png"); settings(); p = screen(); press("row|Clock"); wait(lambda: shows("clock|dots"), 3); time.sleep(0.6); ok("without a wallpaper the previews are on white", ks.look().getpixel((700, 700)) == 255); press("Back", 0.5); press("Close", 0.8); p.wait(3)


PLACES = {"springfield": '{"results":[{"name":"Springfield","latitude":37.21533,"longitude":-93.29824,"country":"United States","admin1":"Missouri","postcodes":["1","2"]},{"name":"Springfield","latitude":39.80172,"longitude":-89.64371,"country":"United States","admin1":"Illinois"}]}',
          "berlin": '{"results":[{"name":"Berlin","latitude":52.52437,"longitude":13.41053,"admin1":"Land Berlin","country":"Germany"},{"name":"M\\u00fcnchen \\ud83d\\ude00 \\u202eabc\\n\\tx","latitude":48.13743,"longitude":11.57549,"country":"Germany"},{"name":"No numbers","latitude":"1","longitude":2},{"name":"Off the world","latitude":91,"longitude":2},{"latitude":1,"longitude":2}, 5, null]}',
          "none": '{"generationtime_ms":0.1}', "broken": '{"results":[{"name":', "html": "<html>Log in</html>", "deep": "[" * 5000, "error": '{"error":true,"reason":"x"}'}


def part_place():
    import urllib.parse
    def answer(path):
        name = urllib.parse.unquote(path.split("name=")[1])
        if name == "many": return 429, "text/plain", "no"
        if name == "slow": time.sleep(6)
        return 200, "application/json", PLACES.get(name, PLACES["none"])
    asked = serve(answer, "places.test"); os.environ["INKTOP_TEST_PLACES"] = "http://places.test/search?count=10&name="
    def type_in(text):
        for c in text:
            if c == " ": k = "key space"
            elif c.isalpha(): k = "key %s-" % next("%d-%d-%d %s" % (n + 1, row.index(c) + 1, len(row), c) for n, row in enumerate(("qwertyuiop", "asdfghjkl", "zxcvbnm")) if c in row).split(" ")[0]; k = k[:-1] + " " + c
            press(k); time.sleep(0.05)
    def look_for(name): settled(); type_in(name); press("key done", 0.2)
    settings(clock_style="dots"); p = screen("place", first="key done"); fk.picture("place-typing")
    ok("from the home: straight to typing, and nothing has been sent", not asked)
    press("key done", 0.4); ok("nothing typed is not sent", wait(lambda: shows("at least two letters"), 2) and not asked)
    look_for("springfield"); ok("a list with region and country", wait(lambda: shows("Which one?", "Springfield|Missouri, United States", "Springfield|Illinois, United States"), 5)); time.sleep(0.4); fk.picture("place-found")
    ok("only the typed name was sent, once: %s" % asked, asked == ["/search?count=10&name=springfield"])
    x, y = where("row|239.8"); settled(); ks.tap(x, y + BAR); p.wait(5)
    ok("a tap saves it, rounded, and leads back to the home", (conf("latitude"), conf("longitude"), conf("place"), conf("clock_style")) == ("39.8", "-89.6", "Springfield, Illinois, United States", "dots"))
    p = screen(); ok("System shows it", shows("Weather place|Springfield, Illinois, United States")); press("row|Weather"); ok("its page offers Change and Clear", wait(lambda: shows("Clear", "Change", "Now|"), 3)); time.sleep(0.4); fk.picture("place")
    press("Change", 0.6); wait(lambda: shows("key done"), 3); look_for("berlin"); ok("an answer with odd parts: what is right stays, on one line", wait(lambda: shows("Berlin|Land Berlin, Germany", "abc"), 5) and not shows("No numbers") and not shows("Off the world") and len([l for l in trace() if l[1].startswith("row|")]) == 2)
    press("row|1", 0.6); ok("changed", wait(lambda: conf("latitude") == "52.5" and conf("place") == "Berlin, Land Berlin, Germany", 3)); ok("back in System, which says so", wait(lambda: shows("The weather is now for Berlin", "row|Clock"), 3))
    for name, words in (("none", "No place is named"), ("broken", "not understood"), ("html", "not understood"), ("deep", "not understood"), ("error", "not understood"), ("many", "too many requests")):
        press("row|Weather", 0.6); wait(lambda: shows("Change"), 3); press("Change", 0.6); wait(lambda: shows("key done"), 3); look_for(name); ok("%s: it says so, and the place stays" % name, wait(lambda: shows(words), 5) and conf("latitude") == "52.5"); press("Back", 0.6); wait(lambda: shows("row|Clock"), 3)
    press("row|Weather", 0.6); wait(lambda: shows("Change"), 3); press("Change", 0.6); wait(lambda: shows("key done"), 3); look_for("slow"); ok("a slow answer can be stopped", wait(lambda: shows("Searching"), 3)); press("Stop", 0.6); ok("  and typing goes on", wait(lambda: shows("key done", "typed slow"), 3)); n = len(asked)
    write(T + "/prop.cmState", "NA\n"); press("key done", 0.5); ok("without Wi-Fi nothing is sent", wait(lambda: shows("Wi-Fi is off"), 3) and len(asked) == n)
    press("key cancel", 0.6); wait(lambda: shows("Clear"), 3); computer(True); press("Clear", 0.6); ok("not cleared while a computer has the drive", wait(lambda: shows("Not saved"), 3) and conf("latitude") == "52.5"); computer(False)
    press("row|Weather", 0.6); wait(lambda: shows("Clear"), 3); press("Clear", 0.6); ok("Clear takes it out of the settings", wait(lambda: conf("latitude") is None and conf("place") is None and conf("clock_style") == "dots", 3)); press("Close", 0.6); p.wait(3)


def leave(name=BROWSER):                        # open another app from the home, seen from outside
    app(name); w = cover(); time.sleep(0.5)
    return w


def raises(m):
    return read(LOG)[m:].count("to the front")


def part_takeover():
    settings(takeover="off")                    # as the first version left it. It means nothing any more
    home(); opened(); time.sleep(6)
    m = mark(); w = leave(); started = time.time(); app(AMAZON)
    ok("an app closes: the home comes back, with one jump", wait(page_shows, 2) and raises(m) == 1); print("     after %.2f s" % (time.time() - started)); gone(w); time.sleep(2)
    n = len(read(T + "/trace.drawn").splitlines()); m = mark(); w = leave(); app(AMAZON); wait(page_shows, 2); time.sleep(2); gone(w)
    ok("coming back draws the page once: %d" % (len(read(T + "/trace.drawn").splitlines()) - n), len(read(T + "/trace.drawn").splitlines()) - n <= 2); time.sleep(1.5)
    m = mark(); app(BROWSER); time.sleep(0.2); app(AMAZON); time.sleep(0.5); w = cover()
    ok("also when Amazon's home draws itself after its event", wait(page_shows, 2.5) and raises(m) == 1); gone(w); time.sleep(2)
    w = leave(); time.sleep(3); ok("other apps are left alone", not page_shows()); app("com.lab126.booklet.settings"); time.sleep(1); ok("also when one opens another", not page_shows()); app(AMAZON); wait(page_shows, 3); gone(w); time.sleep(2)

    m = mark(); koreader(True); app("com.lab126.booklet.reader"); w = cover(); time.sleep(1); app(AMAZON); time.sleep(2.5)
    ok("not while KOReader runs", not page_shows() and raises(m) == 0 and since(m, "waiting: a reader has the screen"))
    koreader(False); ok("but once, right after it has ended", wait(page_shows, 2.5) and raises(m) == 1); gone(w); time.sleep(2)
    m = mark(); koreader(True); app("com.lab126.booklet.reader"); w = cover(); time.sleep(0.6); koreader(False); time.sleep(3)
    ok("KOReader is gone but Amazon's home has not opened yet: it waits", raises(m) == 0); app(AMAZON); ok("and then comes back at once", wait(page_shows, 1) and raises(m) == 1); gone(w); time.sleep(2)
    m = mark(); w = leave(); lock(True); time.sleep(0.3); app(AMAZON); time.sleep(1.5); ok("not while the Kindle is locked", not page_shows() and raises(m) == 0)
    lock(False); ok("but after unlocking", wait(page_shows, 2)); gone(w); time.sleep(2)
    m = mark(); w = leave(); lock(True, tell=False); app(AMAZON); time.sleep(1.5); ok("nor when locked but told late", not page_shows() and raises(m) == 0)
    lock(True); time.sleep(1.5); ok("nor once it is told", not page_shows() and raises(m) == 0)
    lock(False); write(T + "/prop.state", "screenSaver\n"); time.sleep(0.3); lock(False, tell=False); ok("and it comes back after unlocking, also when the state lags behind", wait(page_shows, 3) and raises(m) == 1); gone(w); time.sleep(2)
    m = mark(); w = leave(); lock(True); time.sleep(0.5); lock(False); time.sleep(2); ok("sleep and wake in another app: it stays in front", not page_shows() and raises(m) == 0); app(AMAZON); wait(page_shows, 2); gone(w); time.sleep(2)
    m = mark(); computer(True); time.sleep(0.3); w = leave(); app(AMAZON); time.sleep(1.5); ok("not while a computer has the drive", not page_shows() and raises(m) == 0)
    computer(False); ok("but after ejecting", wait(page_shows, 3)); gone(w); time.sleep(2)
    m = mark(); w = leave(); computer(True, tell=False); app(AMAZON); time.sleep(1.5); ok("nor when the computer has it but that is told late", not page_shows() and raises(m) == 0)
    computer(True); time.sleep(1.2); event("volumd", "driveModeStateChanged 0"); time.sleep(2.5); ok("nor while the drive is not back yet", not page_shows() and raises(m) == 0)
    computer(False, tell=False); ok("but when it is", wait(page_shows, 3) and raises(m) == 1); gone(w); time.sleep(2)


def part_late():                                # seen on the Kindle on 2026-12-27: Amazon's home opened 25 s after the tap, and the page stood still until then
    def tapped():
        global opened_at
        home(); wait(lambda: since(opened_at, "home opens"), 8); ks.shrink(); app(LAUNCHER)
        return time.time()
    settings()
    at = tapped(); time.sleep(12); ok("Amazon's home has not opened yet, and the page is there", page_shows())
    app(AMAZON); time.sleep(1.2); w = cover()
    ok("it opens 12 s late and covers the page 1.2 s after that: the page comes back", wait(page_shows, 5)); time.sleep(3); ok("and stays", page_shows()); gone(w); home("off"); wait(lambda: not processes("inktop-home"), 5)

    # The same, with a question to the Kindle that is not answered for 12 s
    stub("lipc-get-prop", '[ "$1" = -s ] && shift; case "$2" in state) sleep 12 ;; esac; cat "%s/prop.$2" 2>/dev/null' % T)
    m = mark(); at = tapped(); w = cover(); ok("a question that is not answered does not hold up the page", wait(lambda: since(m, "to the front") and page_shows(), 6))
    left = at + 12 - time.time(); time.sleep(max(0, left)); app(AMAZON); time.sleep(1.2); gone(w); w = cover()
    ok("and it also comes back then", wait(page_shows, 6)); time.sleep(3); ok("to stay", page_shows()); gone(w); home("off"); wait(lambda: not processes("inktop-home"), 5)


def part_early():                               # seen on the Kindle on 2026-12-27: Amazon's home opened 0.4 s before the page was made
    global opened_at
    os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
    real = shutil.which("setsid"); stub("setsid", 'case "$*" in *picture.lua*) sleep 2 ;; esac; exec %s "$@"' % real)       # the wallpaper takes long, so the page is late
    for n, when in enumerate(("before", "before, and Inktop is tapped again", "while", "after")):
        paper("early%d.png" % n, 200); settings(wallpaper="early%d.png" % n); w = None
        home(); m = opened_at
        if when.startswith("before"):
            wait(lambda: processes("home.lua"), 5); time.sleep(0.7)
            app(AMAZON); heard = wait(lambda: since(m, 'appActivating 1 "%s"' % AMAZON), 1)
            if "again" in when:
                home(); opened_at = m
            ok("(it was before)", heard and not since(m, "home opens"))
        wait(lambda: since(m, "home opens"), 8)
        if when == "while": app(AMAZON)
        wait(lambda: os.path.exists(T + "/trace.drawn"), 5); ks.shrink()
        if when == "after": time.sleep(0.4); w = cover(); app(AMAZON)
        there = wait(lambda: since(m, "in front to stay"), 8); time.sleep(3); log = read(LOG)[m:]
        ok("Amazon's home opens %s the page is made: the page is in front" % when, there and page_shows())
        ok("  once: %d times brought there" % raises(m), raises(m) == (when == "after") and log.count("in front to stay") == 1 and log.count("home opens") == 1)
        ok("  no warning in the log", not any(b in log for b in ("GTK_IS", "CRITICAL", "WARNING", "FAILED", "crashed")))
        if w: gone(w)
        home("off"); wait(lambda: not processes("inktop-home"), 5)


def window_manager(delay):                      # as on the Kindle: a page is shown a moment after it was asked for, never at once
    write(T + "/delay", str(delay)); wm = subprocess.Popen([sys.executable, HERE + "/fake_manager.py", T + "/delay", str(BAR)], stdout=subprocess.PIPE); wm.stdout.readline()
    return wm


def book():                                     # what a reader does: it draws on the glass, past all windows
    for f in ("XCreateGC", "XSetSubwindowMode", "XFillRectangle", "XFreeGC"): getattr(ks.X, f).argtypes = None
    c = ks.c; ks.X.XCreateGC.restype = c.c_void_p
    d, root = c.c_void_p(ks.d), c.c_ulong(ks.root)
    gc = c.c_void_p(ks.X.XCreateGC(d, root, c.c_ulong(0), None)); ks.X.XSetSubwindowMode(d, gc, 1); ks.X.XSetForeground(d, gc, c.c_ulong(0x777777))
    ks.X.XFillRectangle(d, root, gc, 0, BAR, 1072, 1448 - BAR); ks.X.XFreeGC(d, gc); ks.X.XSync(ks.d, 0)


def part_reader(cases=("at once", "after 2 s", "not at all")):          # how often the page is drawn after a reader has ended
    os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
    write(US + "/verso/verso.sh", '#!/bin/sh\nwhile [ ! -e "%s/leave" ]; do sleep 0.05; done\n' % T, 0o755)
    wm = window_manager(0.1); settings(reader="verso"); home(); opened(); time.sleep(5)
    page = lambda: ks.look().crop((0, BAR, 1072, 1448)).tobytes()
    right = page()
    whole = lambda: read(LOG)[m:].count("the whole page was drawn:")
    for when in cases:
        os.path.exists(T + "/leave") and os.remove(T + "/leave")
        m = mark(); press("read.app", 0.6); koreader(True)
        ok("Verso is open", wait(lambda: since(m, "without a window"), 3))
        w = cover(); time.sleep(0.3); gone(w); time.sleep(0.3)               # what the page misses meanwhile is no reason for one more drawing
        book(); shown = page(); ok("  and the book is on the glass, not our page", shown != right and whole() == 0); w, n = None, len(drawn())
        koreader(False)
        if when == "before its script ends":    # then a book could still come after our drawing
            app(AMAZON); w = cover(); wait(lambda: raises(m) == 1, 3); time.sleep(0.5); book()
        write(T + "/leave"); wait(lambda: since(m, "Verso ended"), 3); ended = time.time()
        if when.startswith("a"):
            time.sleep(2 if "2" in when else 4 if "4" in when else 0)
            app(AMAZON); w = cover()
        time.sleep(max(0, ended + 7.5 - time.time()))
        want = 2 if when in ("after 4 s", "before its script ends") else 1
        ok("Amazon's home opens %s: the page is right" % when, page() == right)
        full = drawn()[n:].count((0, 0, 1072, 1448 - BAR))
        ok("  and was drawn in full %d time(s): %d" % (want, full), full == want); ok("  as the log says", whole() == full)
        print("     " + "\n     ".join(l for l in read(LOG)[m:].splitlines() if "whole" in l or "to the front" in l))
        if w: gone(w)
    home("off"); wm.kill(); wm.wait()


def part_reader2():
    part_reader(("after 4 s", "before its script ends"))


def part_slow(delay, one=True):                 # a window manager that is busy after a reader, and answers late
    os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
    wm = window_manager(0)
    write(US + "/verso/verso.sh", '#!/bin/sh\nwhile [ ! -e "%s/leave" ]; do sleep 0.05; done\n' % T, 0o755)
    settings(reader="verso"); home(); m = opened_at; wait(lambda: since(m, "the home is in front"), 8); app(AMAZON); wait(lambda: since(m, "in front to stay"), 8); time.sleep(5.2)
    page = lambda: ks.look().crop((0, BAR, 1072, 1448)).tobytes()
    right = page(); ok("it opens with one request to the window manager, which answers", raises(m) == 0 and "shown, " in read(LOG)[m:])
    for when, late in (("at once", 0), ("2 s late", 2), ("not at all", None)):
        os.path.exists(T + "/leave") and os.remove(T + "/leave")
        m = mark(); press("read.app", 0.6); koreader(True); wait(lambda: since(m, "without a window"), 3); book(); n, w = len(drawn()), None
        write(T + "/delay", str(delay)); koreader(False); write(T + "/leave"); wait(lambda: since(m, "Verso ended"), 3); ended = time.time()
        if late is not None: time.sleep(late); app(AMAZON); w = cover()
        time.sleep(max(0, ended + (4.5 if late is None else late + (delay + 3.5 if one else 16.5)) - time.time()))
        lines = [l for l in read(LOG)[m:].splitlines() if any(s in l for s in ("to the front", "shown, ", "whole", "no answer", "in front to stay", "FAILED"))]
        full, asks = drawn()[n:].count((0, 0, 1072, 1448 - BAR)), [float(l.split()[0]) for l in lines if "to the front" in l]
        print("     Amazon's home opens %s:\n     " % when + "\n     ".join(lines))
        ok("%s: the page is right" % when, page() == right)
        if late is None: ok("  nothing was asked for, and one full drawing", not asks and full == 1)
        elif one: ok("  one request, one full drawing: %d, %d" % (len(asks), full), len(asks) == 1 and full == 1)
        else: ok("  asked again only after 6 s: %s" % asks, len(asks) == 2 and asks[1] - asks[0] >= 6 and full <= 2)
        write(T + "/delay", "0"); time.sleep(0.5)
        if w: gone(w)
        time.sleep(1)
    home("off"); wm.kill(); wm.wait()


def part_ways_back():
    settings(); home(); opened(); time.sleep(6)
    press("kindle-home.app"); ok("Kindle opens Amazon's, and the page steps aside", wait(lambda: "booklet.home" in calls() and not page_shows(), 3))
    m = mark(); w = leave(); app(AMAZON); time.sleep(2.5); ok("it stays away", not page_shows() and since(m, "paused") and raises(m) == 0); gone(w)
    home(); time.sleep(0.3); app(LAUNCHER); time.sleep(0.2); app(AMAZON); ok("until Inktop is tapped again", wait(page_shows, 4) and read(LOG).count("home starts") == 1); time.sleep(8)

    m = mark(); w = leave(); os.kill(processes("home.lua")[0], signal.SIGKILL)
    ok("after a crash it starts again", wait(lambda: since(m, "restarted, out of sight"), 5)); time.sleep(1); ok("without jumping over the app in front", not page_shows())
    app(AMAZON); ok("and comes back when that app closes", wait(page_shows, 3)); gone(w); time.sleep(2)
    os.kill(processes("home.lua")[0], signal.SIGKILL); ok("a second crash within 10 minutes: it gives up", wait(lambda: since(m, "GAVE UP"), 4) and wait(lambda: not processes("inktop-home"), 4))
    ok("and the reason is in the kept log", "GAVE UP" in read(IK + "/home.log"))
    ok("Amazon's home is what is left", ks.look().getbbox() is None)

    home(); opened(); press("kindle-home.app"); wait(lambda: not page_shows(), 3); m = mark(); os.kill(processes("home.lua")[0], signal.SIGKILL)
    ok("a crash while it is paused: it starts again out of sight", wait(lambda: since(m, "restarted, out of sight"), 5)); app(AMAZON); time.sleep(2); ok("and stays away", not page_shows() and raises(m) == 0)
    home(); app(AMAZON); ok("until Inktop is tapped", wait(page_shows, 4)); home("off"); wait(lambda: not processes("inktop-home"), 5)
    home(); opened(); m = mark(); write(US + "/DESKTOP_OFF"); os.kill(processes("home.lua")[0], signal.SIGKILL)
    ok("DESKTOP_OFF and a crash: it is not started again", wait(lambda: not processes("inktop-home"), 5) and since(m, "DESKTOP_OFF found: not started again")); os.remove(US + "/DESKTOP_OFF")

    home(); opened(); time.sleep(6); w = leave(); write(US + "/DESKTOP_OFF"); app(AMAZON)
    ok("DESKTOP_OFF ends it at the next return", wait(lambda: not processes("inktop-home"), 4) and since(opened_at, "DESKTOP_OFF found")); gone(w)
    home_page = subprocess.Popen(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL); ok("and keeps it from starting", wait(lambda: shows("Inktop is switched off"), 4) and not processes("home.lua"))
    ks.shrink(); press("Close", 0.8); home_page.wait(3); os.remove(US + "/DESKTOP_OFF")
    for f in ("/trace.drawn",): os.remove(T + f)
    m = mark(); both = [subprocess.Popen(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL) for _ in range(2)]; [b.wait(10) for b in both]
    ok("two quick taps start one home", wait(lambda: since(m, "home opens"), 8) and len(processes("home.lua")) == 1 and read(LOG)[m:].count("home starts") == 1); home("off"); ok("home.sh off ends it", wait(lambda: not processes("inktop-home"), 5))


def part_taps():                                # taps at the worst moments: the stand-ins below hold the first one there
    settings()
    LOCK, RUN = TMP + "/inktop-home.lock", TMP + "/inktop-home"
    tap = lambda: subprocess.Popen(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    def one_home(m):                            # one start, one page, and its folder is whole: it still listens
        good = wait(lambda: since(m, "home opens"), 10)
        time.sleep(1)
        starts, pages = read(LOG)[m:].count("home starts"), len(processes("home.lua"))
        with open(RUN + "/events", "r+b", buffering=0) if os.path.exists(RUN + "/events") else open(os.devnull, "wb") as f:
            f.write(b"are you there\n")
        heard = wait(lambda: since(m, "are you there"), 3)
        print("     %d starts, %d pages, %s" % (starts, pages, "it listens" if heard else "it does not listen"))
        return good and starts == 1 and pages == 1 and heard and os.path.exists(RUN + "/home.lua")
    def end():
        home("off"); wait(lambda: not processes("inktop-home"), 6)
        for p in processes("inktop-home"): os.kill(p, signal.SIGKILL)

    real = shutil.which("mkdir")
    stub("mkdir", '%s "$@"; r=$?; case "$*" in *inktop-home) sleep 1 ;; esac; exit $r' % real)
    m = mark(); a = tap(); wait(lambda: os.path.isdir(RUN)); time.sleep(0.3); b = tap(); a.wait(15); b.wait(15)
    ok("a second tap just after the folder was made", one_home(m)); os.remove(T + "/bin/mkdir"); end()

    real = shutil.which("setsid")
    stub("setsid", 'case "$*" in *home.sh*) sleep 1.5 ;; esac; exec %s "$@"' % real)
    m = mark(); a = tap(); a.wait(15); time.sleep(0.3); b = tap(); b.wait(15)
    ok("a second tap while open hands over to run", one_home(m)); os.remove(T + "/bin/setsid"); end()

    dead = subprocess.Popen(["true"]); dead.wait()
    whole = True
    for n in range(6):                          # a lock left behind by a crash, and eight taps at once
        write(LOCK, "%d\n" % dead.pid); write(RUN + "/old", "left behind")
        m = mark(); taps = [tap() for _ in range(8)]; [t.wait(20) for t in taps]
        whole = one_home(m) and not os.path.exists(RUN + "/old") and whole; end()
    ok("a stale lock is cleared, by one of eight taps, six times", whole and not [f for f in os.listdir(TMP) if f.startswith("inktop-home.lock")])

    home(); opened(); m = mark(); script = int(read(LOCK)); os.kill(script, signal.SIGKILL); time.sleep(0.5)
    old = processes("home.lua"); ok("the script was killed, the page is still there", len(old) == 1 and len(processes("ev.")) == 4)
    tap().wait(15); ok("the next tap clears it away and starts anew", one_home(m) and processes("home.lua") != old and len(processes("ev.")) == 4); end()
    other = subprocess.Popen(["sleep", "300"], start_new_session=True, stdout=subprocess.DEVNULL)
    m = mark(); write(LOCK, "%d\n" % other.pid); tap().wait(15)
    ok("a number now used by another program is stale too", one_home(m)); ok("and that program is left alone", other.poll() is None); end(); other.kill()


GRID = """package.path = "%s/?.lua"
local grid = require("grid")
for _, s in ipairs({ { 1072, 1448 }, { 758, 1024 }, { 600, 800 }, { 1236, 1648 }, { 1264, 1680 }, { 1860, 2480 }, { 1072, 1072 } }) do
    local g, last = grid.places(s[1], s[2]), nil
    local good = g.rows >= 1 and g.bottom < s[2]
    for n = 1, g.per_page do
        local x, y = g.corner(n)
        good = good and x >= 0 and x + g.tile <= s[1] and y + g.tile <= s[2] and g.cell(x, y) == n and g.cell(x + g.tile - 1, y + g.tile - 1) == n
        if last and (n - 1) %% 6 ~= 0 then good = good and x - last > g.tile end
        last = x
    end
    local x = g.corner(1); local right = g.corner(6) + g.tile
    print(s[1], s[2], g.rows, g.tile, x, s[1] - right, good)
end
local function list(names) local l = {}; for n, c in names:gmatch("(%%S-)=(%%S*)") do l[#l + 1] = { file = n .. ".app", cell = c ~= "" and c or nil } end; return l end
local function try(names, saved)
    local l = list(names)
    local cells, taken = grid.assign(l, saved, 36)
    local used, free, sum = {}, true, 0
    for _, a in ipairs(l) do free = free and not used[cells[a.file]]; used[cells[a.file] or 0] = true; sum = sum + 1 end
    print("cells", grid.text(l, cells), free and not used[0])
end
try("read=3.1 files=3.2", nil)
try("read=3.1 files=3.2", "read:6.6 files:1.1")
try("read=3.1 files=3.2", "read:2.2 files:2.2")
try("read=3.1 files=3.2 new=", "read:3.2 files:1.1")
try("read=3.1 files=3.2 new=3.1", "read:3.1 files:1.1")
try("read=3.1 files=3.2", "gone:1.1 read:9.9 files:0.0")
try("read=3.1 files=3.2", "read:3.7 files:-1.2 ;rm %%s %%d read:4.4")
try("read=3.1 files=3.2", (":"):rep(5000))
try("a%%b=1.1 a_b=1.2", "a%%25b:2.1 a_b:2.2")
"""


def part_grid():                                # where the cells are, and which app gets which: without a screen
    write(T + "/grid.lua", GRID % (IK + "/home"))
    out = subprocess.run([LUA, T + "/grid.lua"], capture_output=True, text=True); lines = out.stdout.splitlines()
    out.stderr and print(out.stderr)
    sizes = [l.split("\t") for l in lines if not l.startswith("cells")]
    ok("on 1072x1448 six rows of 144 px tiles, 56 px from both sides", sizes[0] == ["1072", "1448", "6", "144", "56", "56", "true"])
    for l in sizes[1:]:
        ok("%sx%s: %s rows of %s px, all on the screen, none over another" % tuple(l[:4]), l[6] == "true" and abs(int(l[4]) - int(l[5])) <= 1 and int(l[2]) >= 1)
    got = [l.split("\t")[1:] for l in lines if l.startswith("cells")]
    for what, want in zip(("nothing saved: the start layout", "a saved layout", "two on one cell: the second goes to the first free one", "a new app takes the first free cell", "a new app does not push another away",
                           "cells that cannot be, and an app that is gone", "a damaged setting: the first word for an app counts", "rubbish: apps that it does not name stand where they start", "names with a % are kept apart"),
                          ("read:3.1 files:3.2", "read:6.6 files:1.1", "read:2.2 files:1.1", "read:3.2 files:1.1 new:1.2", "read:3.1 files:1.1 new:1.2",
                           "read:1.1 files:1.2", "read:1.1 files:1.2", "read:3.1 files:3.2", "a%25b:2.1 a_b:2.2")):
        g = got.pop(0); ok("%s: %s" % (what, g[0]), g == [want, "true"])
    # and on the page
    settings(cells="read:1.1 browser:1.1 terminal:6.6 remote:99.9 gone:2.2 system:x"); home(); opened()
    ok("a damaged setting on the page: every app has a tile, none twice", len({cell_of(f) for f in APPS}) == 7 and cell_of("read") == (1, 1) and cell_of("terminal") == (6, 6)); home("off")
    # Draw, installed by itself: its tile on a home without a layout of its own, on one that was changed before, and on one that has another app in its cell
    os.makedirs(IK + "/draw", exist_ok=True); shutil.copy(ROOT + "/apps/draw/draw.lua", IK + "/draw/"); own_app("draw.app", read(ROOT + "/apps/draw/draw.app").replace("/mnt/us", US)); settings(); home(); opened(); start = {f: cell_of(f) for f in APPS if cell_of(f)}; ok("Draw has a tile, on the cell that its file names", cell_of("draw") == (4, 4)); fk.picture("home-draw"); home("off")
    for what, over in (("a saved layout", {}), ("a saved layout with another app where Draw starts", {"read": (4, 4)})):
        cells = {f: at for f, at in start.items() if f != "draw"}; cells.update(over); settings(cells=" ".join("%s:%d.%d" % (f, *at) for f, at in cells.items())); home(); opened()
        ok("%s: every tile stays where it was, and Draw is there" % what, all(cell_of(f) == at for f, at in cells.items()) and cell_of("draw") and cell_of("draw") not in cells.values()); home("off")


APPS = ("read", "browser", "terminal", "remote", "system", "settings", "kindle-home")


def at(row, column):                            # the middle of a cell, on the screen
    return int(128 + (column - 1) * 163.2), int(472 + (row - 1) * 163.2)


def cell_of(name):                              # also while moving
    for l in trace():
        if l[0] == "free" and (l[1].startswith(name + ".app|") or l[1].startswith("move " + name + ".app")):
            return round((float(l[3]) + BAR - 472) / 163.2) + 1, round((float(l[2]) - 128) / 163.2) + 1


def saved(name):
    return next((w.split(":")[1] for l in read(IK + "/settings.conf").splitlines() if l.startswith("cells=") for w in l[6:].split() if w.startswith(name + ":")), None)


def moving():
    return shows("Done")


def grab(row, column, seconds=0.85):            # hold a tile, and keep the finger there
    settled(); ks.hold(*at(row, column), seconds)


def drag(*cells):
    for c in cells:
        ks.move(*(at(*c) if len(c) == 2 else c[:2])); time.sleep(0.12)


def drop(row, column):
    ks.finger(*at(row, column), 0); time.sleep(0.3)


def thick(row, column):                         # the thick border: black 6 px into the cell, where a normal tile is white
    x, y = at(row, column); im = ks.look()
    v = im.getpixel((x - 66, y)); return v > 195 if "INV" in read(T + "/prop.epdcMode") else v < 60          # in dark mode the other way round


def part_move_dark():
    part_move(("dark",))


def part_move(modes=("light",)):
    for mode in modes:
        os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"
        dark(mode == "dark"); paper("grey.png", 160); settings(wallpaper="grey.png", latitude="1", mine="kept"); home(); opened()
        see = (lambda: ks.look()) if mode == "light" else seen
        write(T + "/opened"); settled()
        ks.finger(*at(3, 1), 1); time.sleep(0.4); ok(mode + ": not yet after 0.4 s", not moving()); time.sleep(0.5)
        ok("after 0.6 s it moves tiles, with Done and the free cells", moving() and sum("free cell" in l[1] for l in trace()) == 29)
        fk.PICTURES and see().save(fk.PICTURES + "/home-moving-%s.png" % mode)
        n = len(drawn()); drag((3, 2), (4, 2), (5, 2)); time.sleep(0.2); new = drawn()[n:]
        ok("the finger's cell gets the outline, and only cells that change are drawn: %d" % len(new), len(new) >= 3 and all(a[2] <= 332 and a[3] <= 332 for a in new) and cell_of("read") == (3, 1))
        fk.PICTURES and see().save(fk.PICTURES + "/home-dragging-%s.png" % mode)
        drop(5, 2); ok("the tile is dropped there, and saved at once", saved("read") == "5.2"); ok("the other settings stay", "wallpaper=grey.png" in read(IK + "/settings.conf") and "mine=kept" in read(IK + "/settings.conf"))
        n = len(drawn()); press("Done"); time.sleep(0.5); new = drawn()[n:]; ok("Done turns around, then one clean drawing of the page ends it: %s" % new, not moving() and len(new) == 2 and new[0][2] == 150 and new[1] == (0, 0, 1072, 1448 - BAR) and cell_of("read") == (5, 2))
        ok("holding opened no app", read(T + "/opened") == "" and " opens " not in read(LOG)[opened_at:].replace("home opens", ""))

        grab(3, 2); drag((4, 1)); drop(4, 1); ok("on another tile the two swap", saved("browser") == "4.1" and saved("system") == "3.2" and moving())
        settled(); ks.finger(*at(4, 1), 1); drag((3, 3), (1, 1)); drop(1, 1); ok("while moving, a tile can be dragged at once", saved("browser") == "1.1")
        settled(); before = read(IK + "/settings.conf"); ks.finger(*at(1, 1), 1); drag((1, 2), (300, 200, 0)); ks.finger(300, 200, 0); time.sleep(0.3)
        ok("lifting outside the grid cancels", read(IK + "/settings.conf") == before and moving() and not thick(1, 1))
        ks.finger(*at(1, 1), 1); drag((1, 2), (1, 1)); drop(1, 1); ok("back where it was changes nothing", read(IK + "/settings.conf") == before)
        settled(); ks.tap(*at(1, 1)); time.sleep(0.3); ok("without dragging: a tap picks a tile", thick(1, 1)); ks.tap(*at(2, 6)); time.sleep(0.3); ok("and a tap on a cell puts it there", saved("browser") == "2.6")
        settled(); ks.tap(*at(2, 6)); time.sleep(0.2); ks.tap(*at(2, 6)); time.sleep(0.3); ok("a second tap lets go of it", not thick(2, 6) and saved("browser") == "2.6")
        ks.tap(*at(6, 6)); time.sleep(0.3); ok("a tap on a free cell alone does nothing", moving() and saved("browser") == "2.6")
        press("Done", 0.6); time.sleep(0.4); ok("nothing was opened", read(T + "/opened") == "" and calls() == "")
        dragged = ks.look().crop((0, BAR, 1072, 1448)).tobytes(); home("off"); home(); opened()
        ok("after a restart all is where it was put", (cell_of("browser"), cell_of("read"), cell_of("system")) == ((2, 6), (5, 2), (3, 2)) and ks.look().crop((0, BAR, 1072, 1448)).tobytes() == dragged)
        press("terminal.app"); ok("and a tap still opens an app", wait(lambda: "kterm" in read(T + "/opened"), 2)); home("off")
    if modes[0] == "dark": return
    own_app("new.app", "name=New\nicon=system.svg\norder=1\nrun=true\n"); os.remove(IK + "/apps/browser.app"); home(); opened()
    ok("a new app takes the first free cell, the others stay", cell_of("new") == (1, 1) and cell_of("read") == (5, 2) and not cell_of("browser")); settled()
    grab(1, 1); drag((2, 6)); drop(2, 6); ok("and it can go where the removed one was", saved("new") == "2.6"); press("Done", 0.6)
    subprocess.run(["sh", "-c", "echo reload 1<> '%s/inktop-home/events'" % TMP]); time.sleep(0.5); ok("settings read again: it stays", cell_of("new") == (2, 6)); home("off")


def part_hold():                                # a finger as the Kindle tells it: button 9 comes while it is held
    settings(); write(T + "/opened"); home(); opened(); time.sleep(1)
    quiet = lambda: read(T + "/opened") == "" and " opens " not in read(LOG)[opened_at:].replace("home opens", "") and calls() == ""
    settled(); ks.move(*at(3, 1))
    for n in range(2, 10): ks.button(n, 1); time.sleep(0.05); ks.button(n, 0)
    ks.button(9, 1); time.sleep(0.9); ks.button(9, 0); time.sleep(0.4)
    ok("buttons 2 to 9 alone do nothing", quiet() and not moving() and not inverted("read.app"))
    x, y = at(3, 1); ks.finger(x - 40, y, 1); time.sleep(0.2); ks.move(x + 30, y); time.sleep(0.1); ok("a finger that moves lets go of the tile", not inverted("read.app"))
    ks.button(9, 1); ks.button(9, 0); time.sleep(0.6); ks.finger(x + 30, y, 0); time.sleep(0.5); ok("  which is neither a hold nor a tap when it lifts", quiet() and not moving())
    ks.hold(x, y, 0.55); ok("0.55 s: button 9 has come, nothing opens", quiet() and not moving() and inverted("read.app")); time.sleep(0.35)
    ok("then moving begins, once", moving() and read(LOG)[opened_at:].count("moving tiles") == 1 and quiet())
    drag((4, 2)); ks.button(9, 1); ks.button(9, 0); drag((5, 3)); time.sleep(0.1); drop(5, 3); ok("a drag and a lift move it, also with button 9 in between", saved("read") == "5.3" and moving() and quiet())
    settled(); ks.hold(*at(5, 3), 0.9); ks.finger(*at(5, 3), 0); time.sleep(0.2); ok("without a drag: a tile stays picked", thick(5, 3)); settled(); ks.quick(*at(6, 1)); time.sleep(0.3); ok("and a tap puts it there", saved("read") == "6.1")
    press("Done", 0.6); time.sleep(0.5); ok("Done", not moving() and quiet())
    ks.quick(*at(3, 5)); ok("a quick tap opens an app, once", wait(lambda: "kterm" in read(T + "/opened"), 3) and (time.sleep(0.5) or read(T + "/opened").count("\n") == 1)); home("off"); wait(lambda: not processes("inktop-home"), 5)

    home(); opened(); p = screen(tile=(4, 1)); m = mark(); row("Screen layout")
    ok("Screen layout in System: the home, with the outlines and Done", wait(lambda: moving() and not processes("system.lua"), 4) and sum("free cell" in l[1] for l in trace()) == 29 and since(m, "arrange")); time.sleep(0.4); fk.picture("home-arrange")
    ok("no tile is picked yet", not any("picked" in l[1] for l in trace())); settled(); ks.finger(*at(4, 1), 1); drag((5, 5)); drop(5, 5); ok("a tile can be dragged at once", saved("system") == "5.5")
    press("Done", 0.6); time.sleep(0.5); ok("Done ends it", not moving()); time.sleep(2); ok("for good", not moving()); home("off"); wait(lambda: not processes("inktop-home"), 5)
    screen(); row("Screen layout"); ok("without the home it says to open Inktop first", wait(lambda: shows("Open Inktop first"), 3)); press("Close", 0.8)


def part_refresh():                             # the trace that moving tiles leaves: one full refresh, after the last drawing, never during a drag or over an app
    conf = read(IK + "/device.conf"); ok("device.conf names the way", "\nFULL_REFRESH=driver " in conf)
    stub("eips", 'echo "$# $* $(wc -l < "%s/trace.drawn")" >> "%s/flashes"' % (T, T))
    flashes = lambda: read(T + "/flashes").splitlines()
    last = lambda: flashes() and flashes()[-1] == "2 -f  %d" % len(drawn())
    os.environ["INKTOP_TEST_CLOCK"] = T + "/now"; write(T + "/now", "2026-09-30 11:11")         # the time stands still: a new minute draws the clock, also after the refresh
    for mode in ("light", "dark"):
        dark(mode == "dark"); write(IK + "/device.conf", conf.replace("FULL_REFRESH=driver ", "FULL_REFRESH=eips ")); write(T + "/flashes", ""); settings(); home(); opened()
        wait(flashes, 3); time.sleep(1.5); ok(mode + ": one for the start, and none without moving", len(flashes()) == 1); write(T + "/flashes", ""); grab(3, 1); drag((4, 4), (5, 5)); time.sleep(1.5); ok("none while dragging", moving() and not flashes()); drop(5, 5); time.sleep(1); ok("nor after a drop, while it goes on", moving() and not flashes())
        press("Done", 0.1); ok("Done: one, after the last drawing", wait(flashes, 3) and last()); time.sleep(1.5); ok("only one", len(flashes()) == 1)
        settled(); grab(5, 5); drag((3, 1)); drop(3, 1); press("Done", 0.1); wait(lambda: len(flashes()) == 2, 3); grab(3, 1); n = len(flashes()); again = moving(); drag((4, 4)); time.sleep(1); ok("moving again at once: the one before it has come already", again and n == len(flashes()) == 2); drop(4, 4); press("Done", 0.1); ok("and one when that has ended", wait(lambda: len(flashes()) > n, 3) and last()); time.sleep(1.5); ok("once for it", len(flashes()) == n + 1)
        # A finger that comes before the refresh. The page takes touches 0.5 s after it has changed, and the refresh comes after 0.6 s: when the finger was too late, once more
        first = False
        for _ in range(8):
            settled(); grab(4, 4); drop(4, 4); n = len(flashes()); press("Done", 0.1); wait(lambda: not moving(), 2)
            wait(lambda: time.time() - os.stat(T + "/trace").st_mtime >= 0.52, 2); ks.hold(*at(4, 4), 0.85); first = moving() and len(flashes()) == n
            if first: break
            ks.finger(*at(4, 4), 0); time.sleep(0.5); moving() and press("Done", 0.1); wait(lambda: not moving(), 2); time.sleep(1.5)
        time.sleep(1); ok("a finger that is there before it: it waits", first and moving() and len(flashes()) == n); ks.finger(*at(4, 4), 0); time.sleep(0.3); press("Done", 0.1); ok("  and comes after that move", wait(lambda: len(flashes()) > n, 3) and last()); time.sleep(1.5); ok("  one for both", len(flashes()) == n + 1)
        n = len(flashes()); settled(); grab(4, 4); w = cover(); time.sleep(0.5); ks.finger(*at(5, 5), 0); time.sleep(1.5); ok("an app comes up: not over it", not moving() and len(flashes()) == n); app(AMAZON); gone(w); ok("once, when the home is back", wait(lambda: len(flashes()) > n, 6)); time.sleep(3.5); ok("and only once", len(flashes()) == n + 1 and last())
        n = len(flashes()); grab(4, 4); lock(True); time.sleep(0.7); ks.finger(*at(5, 5), 0); time.sleep(0.5); lock(False); time.sleep(3); ok("locked: the lock picture cleans the glass, so none", not moving() and len(flashes()) == n)
        before = read(IK + "/settings.conf"); os.remove(IK + "/settings.conf"); os.makedirs(IK + "/settings.conf/x"); grab(4, 4); drag((6, 6)); drop(6, 6); ok("it cannot be saved: one", wait(lambda: len(flashes()) > n, 4)); time.sleep(1.5); press_popup("Close"); time.sleep(1.5); ok("only one", len(flashes()) == n + 1); shutil.rmtree(IK + "/settings.conf"); write(IK + "/settings.conf", before); home("off")
    dark(False); write(IK + "/device.conf", conf); settings(); os.makedirs(T + "/root/dev", exist_ok=True); write(T + "/root/dev/fb0", "x" * 200); n = len(flashes()); home(); opened(); grab(3, 1); ks.finger(*at(3, 1), 0); press("Done", 0.1)
    ok("a driver that refuses is only a line in the log", wait(lambda: since(opened_at, "full refresh: not done"), 3) and len(flashes()) == n and read(T + "/root/dev/fb0") == "x" * 200); os.remove(T + "/root/dev/fb0"); ok("the home goes on", wait(page_shows, 3)); home("off")
    write(T + "/request.lua", 'package.path = arg[1] .. "/?.lua"; local n, r = require("ui").refresh_request(1072, 1448, arg[2] == "turned"); io.write(string.format("%x ", n)); local w = require("ffi").cast("uint32_t *", r); for i = 0, 19 do io.write(w[i], " ") end')
    asked = lambda *a: subprocess.run([os.environ["INKTOP_TEST_LUAJIT"], T + "/request.lua", IK + "/ui", *a], capture_output=True, text=True).stdout.split()
    ok("what the driver is asked: the whole screen, full, 16 greys", asked() == ["4050462e"] + "0 0 1072 1448 2 1 1 4096 0 0 0 0 0 0 0 0 0 0 1 2".split()); ok("turned: only the flag differs", asked("turned")[9] == "1")


def part_back():                                # what was there before leaves a shadow: one full refresh once the home is in front to stay, for each return
    conf = read(IK + "/device.conf"); write(IK + "/device.conf", conf.replace("FULL_REFRESH=driver ", "FULL_REFRESH=eips ")); write(T + "/flashes", "")
    stub("eips", 'echo "$(wc -l < "%s/trace.drawn") $(grep -c "in front to stay\\|in front again" "%s")" >> "%s/flashes"' % (T, LOG, T)); flashes = lambda: read(T + "/flashes").splitlines()
    os.environ["INKTOP_TEST_TIME"] = "2026-09-30 11:11"; write(US + "/verso/verso.sh", '#!/bin/sh\nwhile [ ! -e "%s/leave" ]; do sleep 0.05; done\n' % T, 0o755)
    own_app("fails.app", "name=Fails\nicon=system.svg\norder=80\nrun=exit 7\n")
    def once(what, n, more=1, seconds=7):
        wait(lambda: len(flashes()) >= n + max(more, 1), seconds if more else 3.5); time.sleep(1.8); got = len(flashes()) - n; landed = read(LOG).count("in front to stay") + read(LOG).count("in front again")
        ok("%s: %s: %d" % (what, "one full refresh" if more else "none", got), got == more and page_shows() and (not more or flashes()[-1] == "%d %d" % (len(drawn()), landed)))
        return len(flashes())
    settings(reader="verso"); home(); wait(lambda: since(opened_at, "home opens"), 8); ks.shrink(); time.sleep(1); ok("not before Amazon's home has opened", not flashes()); app(AMAZON); n = once("the start", 0)
    time.sleep(5); m = mark(); press("kindle-home.app"); wait(lambda: not page_shows(), 3); w = cover(); time.sleep(1); ok("never over Amazon's home", len(flashes()) == n); home(); time.sleep(0.3); app(LAUNCHER); time.sleep(0.2); app(AMAZON); n = once("back from Amazon's home, tapped in the library", n); gone(w)
    time.sleep(5); w = leave(); time.sleep(1.5); ok("never over an app", len(flashes()) == n); app(AMAZON); n = once("back from an app", n); gone(w)
    time.sleep(5); w = leave(); app(AMAZON); time.sleep(1); wait(lambda: raises(m) > 0, 3); w2 = cover(); n = once("back, and Amazon's home covers the page once more", n); gone(w); gone(w2)
    time.sleep(5); w = cover(); time.sleep(1); gone(w); n = once("an app closes and nothing else comes", n)
    for when in ("Amazon's home opens", "nothing opens"):
        time.sleep(5); os.path.exists(T + "/leave") and os.remove(T + "/leave"); m = mark(); press("read.app", 0.6); koreader(True); wait(lambda: since(m, "without a window"), 3); time.sleep(1); ok("never over a reader", len(flashes()) == n); koreader(False); write(T + "/leave"); w = None
        if when.startswith("A"): app(AMAZON); w = cover()
        n = once("back from a reader, %s" % when, n)
        if w: gone(w)
    time.sleep(5); lock(True); time.sleep(1); lock(False); n = once("after unlocking", n, 0)
    lock(True); w = cover(); time.sleep(1); gone(w); lock(False); n = once("also when the lock screen covers the page", n, 0)
    w = cover(); time.sleep(0.3); lock(True); time.sleep(1); lock(False); gone(w); n = once("and when that was told late", n, 0)
    press("fails.app"); wait(lambda: any("Fails did not open" in str(l) for l in popup_trace()), 3); press_popup("Close"); n = once("a popup closes", n, 0); home("off"); write(IK + "/device.conf", conf)


def part_stop():                                # what happens during a drag
    os.environ["INKTOP_TEST_SPEED"] = "20"; settings(); home(); opened()
    def dragging():
        grab(3, 1); drag((4, 4), (5, 5)); return read(IK + "/settings.conf")
    before = dragging(); n = len(drawn()); time.sleep(4); ok("the clock's minute never draws over a drag", len(drawn()) == n and moving())
    drop(5, 5); ok("which goes on afterwards", saved("read") == "5.5"); n = len(drawn()); press("Done", 0.6); time.sleep(0.5); ok("and then the clock is right again", len(drawn()) > n); home("off")
    del os.environ["INKTOP_TEST_SPEED"]; settings(); home(); opened()
    for what, begin, end in (("an app comes up", lambda: cover(), lambda w: (app(AMAZON), gone(w))), ("a computer takes the drive", lambda: computer(True), lambda w: computer(False)), ("the Kindle is locked", lambda: lock(True), lambda w: lock(False))):
        before = dragging(); w = begin(); time.sleep(0.7); ks.finger(*at(5, 5), 0); time.sleep(0.5)
        ok(what + ": moving ends, nothing is moved", since(opened_at, "moving ends") and read(IK + "/settings.conf") == before); end(w); time.sleep(3)
        ok("  and the page is whole again", not moving() and cell_of("read") == (3, 1) and wait(page_shows, 3))
        opened_at_now = mark(); globals()["opened_at"] = opened_at_now
    # It cannot be saved: the settings file is a folder
    before = read(IK + "/settings.conf"); os.remove(IK + "/settings.conf"); os.makedirs(IK + "/settings.conf/x"); grab(3, 1); drag((5, 5)); drop(5, 5)
    ok("not saved: it says so, and the tile goes back", wait(lambda: any("Not saved" in str(l) for l in popup_trace()), 3) and cell_of("read") == (3, 1)); press_popup("Close"); shutil.rmtree(IK + "/settings.conf"); write(IK + "/settings.conf", before)
    time.sleep(0.5); grab(3, 1); ks.finger(*at(3, 1), 0); start = time.time()
    ok("held and lifted: it waits for a tap", wait(moving, 1)); time.sleep(20); ks.tap(*at(6, 6)); time.sleep(20); ok("a touch starts the 30 s again", moving())
    n = mark(); ok("30 s without a touch end it", wait(lambda: not moving(), 14)); time.sleep(2); ok("and ask for one full refresh", read(LOG)[n:].count("full refresh: ") == 1); home("off")


parts = {"screenshot": part_screenshot, "icon": part_icon, "page": part_page, "paper": part_paper, "broken": part_broken, "apps": part_apps, "many": part_many, "weather": part_weather, "system": part_system, "clock": part_clock, "clock-page": part_clock_page, "place": part_place,
         "takeover": part_takeover, "late": part_late, "hold": part_hold, "slow01": lambda: part_slow(0.1), "slow3": lambda: part_slow(3), "slow8": lambda: part_slow(8, False), "early": part_early, "reader": part_reader, "reader2": part_reader2, "ways": part_ways_back, "mode": part_mode, "read": part_read, "grid": part_grid, "move": part_move, "move-dark": part_move_dark, "mode2": part_mode2, "minute": part_minute, "stop": part_stop, "refresh": part_refresh, "back": part_back, "taps": part_taps}
if __name__ == "__main__":
    run_parts(parts, 16)                        # all at once would be too much beside the other tests: then taps come late
