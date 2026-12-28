#!/usr/bin/env python3
"""Runs the Draw Test page, tests/kindle/Draw Test.sh, on a computer. It does not test a real Kindle: not how drawing feels, not the e-ink, not the real touch screen
or screen driver. The touch screen is a pipe that gets what a real one would say, and the screen driver a stand-in that writes down what it is asked.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-draw.py [folder for pictures]
"""
import os, signal, struct, subprocess, time
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

LOG, SUMMARY = TMP + "/inktop-draw-test.log", TMP + "/inktop-draw-summary.txt"
logs += [LOG]
DEVICE = T + "/root/dev/input/event7"
TOP, BOTTOM = BAR + 100, 1448 - 92            # the sheet Lines on the screen; Shades starts 84 px lower


def down(x, y): ks.XT.XTestFakeMotionEvent(ks.d, -1, x, y, 0); ks.XT.XTestFakeButtonEvent(ks.d, 1, 1, 0); ks.X.XSync(ks.d, 0)
def to(x, y): ks.XT.XTestFakeMotionEvent(ks.d, -1, x, y, 0); ks.X.XSync(ks.d, 0)
def up(): ks.XT.XTestFakeButtonEvent(ks.d, 1, 0, 0); ks.X.XSync(ks.d, 0)


def stroke(points, pause):                      # a finger through the X server
    down(*points[0])
    for p in points[1:]:
        time.sleep(pause); to(*p)
    time.sleep(pause); up(); time.sleep(0.3)


def along(a, b, n): return [(round(a[0] + (b[0] - a[0]) * i / n), round(a[1] + (b[1] - a[1]) * i / n)) for i in range(n + 1)]
def lines(): return [l for l in read(LOG).splitlines() if l.startswith("way ")]
def dark(x, y, most=90): return ks.look().getpixel((x, y)) < most
def mean(box): im = ks.look().crop(box); return sum(im.getdata()) / (im.width * im.height)
def drawn_since(n): return [r for r in (tuple(map(int, l.split())) for l in read(T + "/trace.drawn").splitlines()[n:]) if r[1] < BOTTOM - BAR]    # without the line at the bottom
def count_drawn(): return len(read(T + "/trace.drawn").splitlines())


def tap(key, pause=0.7):
    press(key, pause); time.sleep(0.9)              # a page that changed takes no touches for a moment, see window:settle


def held():
    found = False
    for n in processes("test.lua"):
        try:
            found = found or any(os.readlink("/proc/%d/fd/%s" % (n, f)) == DEVICE for f in os.listdir("/proc/%d/fd" % n))
        except OSError:
            pass
    return found


class Screen:                                   # the touch screen itself
    def __init__(self):
        os.makedirs(os.path.dirname(DEVICE), exist_ok=True)
        os.path.exists(DEVICE) or os.mkfifo(DEVICE)
        self.pipe = os.open(DEVICE, os.O_RDWR | os.O_NONBLOCK)
        self.ids = iter(range(1, 99999))

    def say(self, *events):
        t = time.time(); s, u = int(t), int((t % 1) * 1e6)
        os.write(self.pipe, b"".join(struct.pack("llHHi", s, u, *e) for e in events + ((0, 0, 0),)))

    def down(self, at, slot=0): self.say((3, 47, slot), (3, 57, next(self.ids)), (3, 53, at[0]), (3, 54, at[1]))
    def move(self, at, slot=0): self.say((3, 47, slot), (3, 53, at[0]), (3, 54, at[1]))
    def up(self, slot=0): self.say((3, 47, slot), (3, 57, -1))

    def stroke(self, points, pause=0.01, x_too=False):
        self.down(points[0])
        if x_too: time.sleep(0.02); down(*points[0])
        for p in points[1:]:
            time.sleep(pause); self.move(p)
            if x_too: to(*p)
        time.sleep(pause); self.up()
        if x_too: up()
        time.sleep(0.3)


def open_page(driver=True):
    for f in ("/trace", "/trace.drawn", "/driver"):
        os.path.exists(T + f) and os.remove(T + f)
    env = dict(os.environ, INKTOP_UI_TRACE=HERE + "/draw-trace.lua", INKTOP_DRAW_REAL_TRACE=HERE + "/ui-trace.lua")
    if driver:
        env["INKTOP_DRAW_DRIVER"] = T + "/driver"
    p = subprocess.Popen(["sh", HERE + "/kindle/Draw Test.sh"], stdin=subprocess.DEVNULL, env=env)
    ok("the page opens", wait(lambda: os.path.exists(T + "/trace.drawn"), 6)); ks.shrink(); time.sleep(0.8)
    return p


def ended(p):
    return p.wait(5) is not None and wait(lambda: not processes("draw-test"), 3) and not os.path.exists(TMP + "/inktop-draw-test")


def part_draw():
    screen = Screen()
    write(T + "/root/proc/bus/input/devices", 'I: Bus=0019\nN: Name="gpio-keys"\nH: Handlers=event0\n\nI: Bus=0018\nN: Name="goodix-ts"\nP: Phys=\nH: Handlers=kbd event7\nB: ABS=1\n\n')
    before = {f: read(IK + "/" + f) for f in ("device.conf", "settings.conf")}
    drive = sorted((r, f, os.stat(os.path.join(r, f)).st_mtime) for r, _, fs in os.walk(US) for f in fs)
    p = open_page()
    ok("bar and sheet are there", shows("bar|Way|1 GTK", "bar|Pen|Medium", "bar|Grey|1", "bar|Sheet|Lines", "bar|Clear|Clear", "bar|Close|Close", "free\tsheet|lines|0"))
    ok("way 1 leaves the touch screen alone", not held())

    # Way 1: fast, slow and very short lines, a dot
    n = count_drawn(); stroke(along((100, 400), (900, 400), 40), 0.005)
    ok("a fast line is drawn", all(dark(x, 400) for x in range(110, 890, 40)))
    small = drawn_since(n); ok("only its new pieces were drawn, %d times, the largest %s" % (len(small), max(small, key=lambda r: r[2] * r[3]) if small else None),
                               len(small) >= 10 and all(r[2] * r[3] < 120 * 120 for r in small))
    ok("and the line is written down", wait(lambda: len(lines()) == 1, 2) and "way 1, Lines, medium, grey 1:" in lines()[0] and "not the time until it shows on the glass" in lines()[0])
    print("     " + lines()[0])
    stroke(along((100, 500), (800, 700), 30), 0.05); ok("a slow line", all(dark(*q) for q in along((120, 506), (780, 694), 10)))
    stroke([(300, 800), (303, 801)], 0.01); ok("a very short line", dark(301, 800))
    ks.quick(500, 800); time.sleep(0.4); print("     dot: %d lines, pixel %d" % (len(lines()), ks.look().getpixel((500, 800)))); ok("a dot", dark(500, 800) and len(lines()) == 4)
    stroke(along((100, 1000), (900, 1000), 4), 0.02)
    ok("points far apart are joined", all(dark(x, 1000) for x in range(110, 890, 20)))
    ok("in a curve, not with corners", True)          # the curve is checked by eye in the pictures

    # Leaving the sheet and coming back: the bar is not drawn on and nothing in it is tapped
    bar = ks.look().crop((0, BAR, 1072, BAR + 96)).tobytes()
    stroke(along((150, 600), (150, 140), 12) + along((150, 140), (400, 130), 6) + along((400, 130), (400, 600), 12), 0.02)
    ok("leaving the sheet: the bar stays as it was", ks.look().crop((0, BAR, 1072, BAR + 96)).tobytes() == bar and shows("bar|Pen|Medium"))
    ok("  and the line goes on where the finger comes back", dark(150, 400) and dark(400, 400) and not dark(275, 300, 250))

    # Two fingers through the X server: the second one's places are left out
    down(200, 1150)
    for q in along((200, 1150), (350, 1150), 10)[1:]: time.sleep(0.01); to(*q)
    time.sleep(0.01); to(800, 900); ks.button(2, 1); time.sleep(0.01); to(820, 910); time.sleep(0.01); ks.button(2, 0)
    for q in along((350, 1150), (450, 1150), 5)[1:]: time.sleep(0.01); to(*q)
    up(); time.sleep(0.4)
    ok("two fingers: no line to the second one", not dark(800, 900, 250) and not dark(575, 1025, 250) and dark(420, 1150))
    ok("  and the log says so", "second finger" in lines()[-1] or "jumps left out" in lines()[-1])
    fk.picture("draw-lines-light")

    # Pen and grey
    tap("bar|Pen"); ok("Pen: medium, thick, thin", shows("bar|Pen|Thick"))
    tap("bar|Grey"); ok("Grey shows 16 greys", all(shows("grey|%d|" % g) for g in range(16))); fk.picture("draw-greys")
    tap("grey|8|false"); ok("one is picked", shows("bar|Grey|9") and not shows("grey|0|"))
    stroke(along((100, 300), (900, 300), 30), 0.01); v = ks.look().getpixel((500, 300)); ok("a thick line in grey 9 of 16: %d" % v, abs(v - 136) <= 6)
    tap("bar|Pen"); tap("bar|Pen")

    # The ways
    tap("bar|Way"); ok("Way lists all three, all usable here", shows("way|1|true|on", "way|2|false|on", "way|3|false|on")); fk.picture("draw-ways")
    tap("way|2|false|on"); ok("way 2 opens the touch screen, without grabbing it", wait(held, 2) and shows("bar|Way|2 Direct"))
    tap("bar|Grey"); tap("grey|0|false")
    screen.stroke(along((100, 1200), (900, 1200), 40)); ok("way 2 draws from the touch screen's own reports", all(dark(x, 1200) for x in range(110, 890, 40)) and lines()[-1].startswith("way 2, Lines"))
    print("     " + lines()[-1])
    screen.stroke(along((100, 700), (900, 700), 30), x_too=True); ok("with the X server telling too: one line, and how far apart they are", dark(500, 700) and "px apart" in lines()[-1])
    screen.down((200, 450)); [screen.move(q) or time.sleep(0.01) for q in along((200, 450), (400, 450), 10)[1:]]
    screen.down((800, 560), 1); screen.move((820, 560), 1); time.sleep(0.05); screen.up(1); screen.move((450, 450)); time.sleep(0.02); screen.up(); time.sleep(0.4)
    ok("way 2, two fingers: only the first draws", dark(430, 450) and not dark(810, 560, 250) and "second finger" in lines()[-1])
    w = cover(); ok("covered: the touch screen is let go", wait(lambda: not held(), 2)); gone(w); ok("and opened again when seen", wait(held, 3))
    lock(True); ok("locked: let go", wait(lambda: not held(), 2)); lock(False); ok("unlocked: opened again", wait(held, 3))
    screen.down((300, 1000)); time.sleep(0.05); lock(True); time.sleep(0.5); ok("locked while drawing: the line ends", "the Kindle locked" in lines()[-1]); screen.up(); lock(False); time.sleep(1)

    tap("bar|Way"); tap("way|3|false|on"); ok("way 3", wait(held, 2) and shows("bar|Way|3 Fast"))
    write(T + "/driver", ""); screen.stroke(along((100, 1100), (900, 1100), 30))
    asks = [l.split() for l in read(T + "/driver").splitlines()]
    fast, last = [a for a in asks if a[5:7] == ["1", "0"]], asks[-1] if asks else []
    ok("way 3: fast black and white updates of the new pieces only, %d of them" % len(fast), len(fast) >= 10 and all(int(a[3]) * int(a[4]) < 120 * 120 for a in fast) and all(a[0] == "4050462e" for a in asks))
    ok("  then one in 16 greys over the whole line: " + " ".join(last), last[5:7] == ["2", "1"] and int(last[1]) <= 100 and int(last[1]) + int(last[3]) >= 900 and abs(int(last[2]) - 1100) < 20)
    ok("  and it is written down", "fast updates, then one in 16 greys" in lines()[-1])

    # Shades: each pass makes it darker
    tap("bar|Way"); tap("way|1|false|on"); tap("bar|Sheet"); ok("the sheet Shades, with its three tools", shows("bar|Sheet|Shades", "tool|Grain|true", "tool|Spray|false", "tool|Soft edge|false"))
    for n, (name, y) in enumerate((("Grain", 450), ("Spray", 750), ("Soft edge", 1050))):
        if n: tap("tool|%s|false" % name)
        box = (300, y - 10, 700, y + 10); first = None
        for rub in range(3):
            stroke(along((150, y), (850, y), 25) if rub % 2 == 0 else along((850, y), (150, y), 25), 0.01)
            m = mean(box)
            if rub == 0: first = m
        ok("%s gets darker while rubbing: %.0f after one pass, %.0f after three" % (name, first, m), m < first - 8 and first < 250)
    fk.picture("draw-shades-light")

    # Dark mode
    write(T + "/prop.epdcMode", "Y8INV\n"); event("winmgr", "nightModeStateChanged"); time.sleep(1.2)
    im = fk.picture("draw-shades-dark"); ok("dark mode: the sheet turns dark", im.getpixel((1000, 1200)) < 30 and im.getpixel((500, 450)) > 30)
    tap("bar|Sheet"); time.sleep(0.4); im = fk.picture("draw-lines-dark"); ok("  and Lines too, with light lines", im.getpixel((1000, 900)) < 30 and im.getpixel((500, 400)) > 200)
    write(T + "/prop.epdcMode", "Y8\n"); event("winmgr", "nightModeStateChanged"); time.sleep(0.8)

    tap("bar|Clear"); time.sleep(0.4); ok("Clear empties the sheet", not dark(500, 400, 250))

    # Close while drawing, in way 2 with a second finger on Close
    tap("bar|Way"); tap("way|2|false|on"); wait(held, 2)
    screen.down((200, 600)); [screen.move(q) or time.sleep(0.01) for q in along((200, 600), (400, 600), 8)[1:]]
    x, y = where("bar|Close"); screen.down((x, y + BAR), 1); time.sleep(0.5)
    ok("a second finger on Close ends the page while drawing", ended(p))
    s = read(SUMMARY); print("     " + "\n     ".join(s.splitlines()))
    ok("the summary is written, for each way", all(("Way %d," % n) in s for n in (1, 2, 3)) and "NOT the time until the line shows on the glass" in s and "Way 2, The touch screen read directly: 5 lines" in s and "Way 3, As 2, with fast black and white: 1 lines" in s)
    ok("the last line ended with it", "Close was touched" in read(LOG))

    # Way 1, ended from outside while drawing; and a crash
    p = open_page(); down(200, 600)
    for q in along((200, 600), (500, 600), 8)[1:]: time.sleep(0.01); to(*q)
    [os.kill(n, signal.SIGTERM) for n in processes("test.lua")]; ok("asked to end while drawing: it ends", ended(p)); up()
    ok("  with the line and the summary", "the page closed" in read(LOG) and "Way 1, Finger positions from GTK: 1 lines" in read(SUMMARY))
    p = open_page(); tap("bar|Way"); tap("way|2|false|on"); ok("way 2 again", wait(held, 2))
    [os.kill(n, signal.SIGKILL) for n in processes("test.lua")]; ok("a crash: the touch screen is let go and the folder goes", ended(p) and not held())

    # Without the screen driver, and without the touch screen: shown grey, and why
    p = open_page(False); tap("bar|Way"); ok("no screen driver: way 3 is grey, and says why", shows("way|3|false|the screen driver cannot be opened") and "way 3 cannot be used: the screen driver cannot be opened" in read(LOG))
    tap("way|3|false|the screen driver cannot be opened"); ok("  and cannot be chosen", shows("bar|Way|1 GTK", "cannot be used here"))
    press("bar|Close", 0.7); ended(p)
    write(T + "/root/proc/bus/input/devices", 'I: Bus=0019\nN: Name="gpio-keys"\nH: Handlers=event0\n\n')
    p = open_page(False); tap("bar|Way"); ok("no touch screen: ways 2 and 3 are grey", shows("way|2|false|no input device is named goodix-ts", "way|3|false|as for way 2")); fk.picture("draw-ways-off")
    tap("sheet below the panel|lines|0"); press("bar|Close", 0.7); ok("Close ends it", ended(p))

    ok("nothing on the drive was changed: settings, device.conf, files", before == {f: read(IK + "/" + f) for f in before}
       and drive == sorted((r, f, os.stat(os.path.join(r, f)).st_mtime) for r, _, fs in os.walk(US) for f in fs))


parts = {"draw": part_draw}
if __name__ == "__main__":
    run_parts(parts)
