#!/usr/bin/env python3
"""Runs Draw, apps/draw/, on a computer: its tools, Undo, zoom, its files and its look. It does not test a real Kindle: not how drawing feels, not the e-ink,
not whether the status bar goes in Full canvas, not how fast it is there.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-draw-app.py [part] [folder for pictures]
"""
import glob, math, os, re, shutil, signal, struct, subprocess, sys, time
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *
from PIL import Image, ImageChops

DRAWINGS, PICTURES = IK + "/drawings", US + "/pictures/Drawings"
LOG = TMP + "/inktop-draw.log"
logs += [LOG]
TOP = BAR + 88                                  # where the sheet can be seen on the screen
HIGH = 1448 - TOP                               # of a new drawing. An old one is 1448 high, and its top lies under the bars
BREAK = 2 ** 30


# The page -----------------------------------------------------------------------------------------------------------------------------------------------------
def open_draw(shrink=True):
    """Starts Draw. A write that does not fit gives an error in it, as on a full drive, and does not end it."""
    for f in (T + "/trace", T + "/trace.drawn"):
        os.path.exists(f) and os.remove(f)
    p = subprocess.Popen(["sh", "-c", "trap '' XFSZ; exec sh \"$0\" draw", IK + "/app.sh"], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    ok("Draw opens", wait(lambda: shows("touch"), 10))
    if shrink: ks.shrink(); time.sleep(0.5)
    return p


def pid(): return processes("/draw.lua")[0]
def closed(p): return wait(lambda: p.poll() is not None, 8)
def stop(p, how=signal.SIGTERM): os.kill(pid(), how); return closed(p)
def leave(p): press("home", exact=True); return closed(p) and wait(lambda: shows("draw.app|"), 8)          # the home that opens then writes to the same trace: not over that of the next Draw


def tap(key, exact=True):                       # by the exact name in the trace, whatever its state is
    def find():
        for l in reversed(trace()):             # what lies on top comes last
            if l[0] == "free" and (l[1] == key or re.fullmatch(re.escape(key) + "( on| lit)*", l[1])): return int(float(l[2])), int(float(l[3]))
    wait(find, 4)
    at = find()
    if not at: raise LookupError(key + "\n" + read(T + "/trace"))
    ks.quick(at[0], at[1] + BAR); time.sleep(0.12)


def option(tool, *keys):                        # opens the options of a tool, taps some of them, and closes the box again
    wait(lambda: not shows("free\tbox "), 5)          # the trace may still show a box that a tap has closed, and then another tool seems to be lit
    if not shows("free\t" + tool + " lit"): tap(tool)
    tap(tool); wait(lambda: shows("box " + tool))
    for k in keys: tap(k); wait(lambda: shows("free\t" + k + " on\t"), 5)          # rows come and go with a style: the next one is looked for when Draw has followed
    ks.quick(1066, 1200); wait(lambda: not shows("box " + tool), 5); time.sleep(0.12)


def grey(n): tap("grey " + bar_grey(), True); tap("grey %d" % n) if n != int(bar_grey()) else None; ks.quick(1066, 1200); time.sleep(0.12)
def bar_grey(): return next(l[1].split()[1] for l in trace() if l[0] == "free" and l[1].startswith("grey "))


def slide(name, value, high):                   # a tap on the track of a slider
    low, up = (266, 754) if name == "Size" else (351, 851)
    y = next(int(float(l[3])) for l in trace() if l[1].startswith(name + " slider"))
    ks.quick(round(low + (up - low) * value / high), y + BAR); time.sleep(0.12)


def stroke(points, pause=0.006):
    XT, d = ks.XT, ks.d
    XT.XTestFakeMotionEvent(d, -1, round(points[0][0]), round(points[0][1]), 0); XT.XTestFakeButtonEvent(d, 1, 1, 0); ks.X.XSync(d, 0)
    for x, y in points[1:]:
        time.sleep(pause); XT.XTestFakeMotionEvent(d, -1, round(x), round(y), 0); ks.X.XSync(d, 0)
    time.sleep(max(pause, 0.02)); XT.XTestFakeButtonEvent(d, 1, 0, 0); ks.X.XSync(d, 0); time.sleep(0.12)


def line(a, b, n=20): return [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n + 1)]
def wave(x, y, w=260, high=24, n=40): return [(x + w * i / n, y + high * math.sin(i / n * 7)) for i in range(n + 1)]
def dot(x, y): ks.quick(x, y); time.sleep(0.12)


def pour(x, y):                                 # a tap with Fill: it takes a moment
    before = ks.look(); ks.quick(x, y); wait(lambda: differ(before, ks.look()), 5)


def busy():                                     # Draw or its screen runs, waits for its turn (R) or for the drive (D): on a busy computer nothing has to move on the page then
    return any(read("/proc/%d/stat" % n).rsplit(")", 1)[-1].split()[:1] in (["R"], ["D"]) for n in processes("/draw.lua") + [fk.server.pid])


def sheet(quiet=0.3):                           # what can be seen of it, once nothing has moved and nobody was busy for a while
    before, since, end = None, time.time(), time.time() + 20
    while time.time() < end:
        work = busy(); now = ks.look().crop((0, TOP, 1072, 1448))
        if not before or work or busy() or ImageChops.difference(before, now).getbbox(): since = time.time()
        elif time.time() - since >= quiet: return now
        before = now; time.sleep(0.04)
    return now


def differ(a, b): return ImageChops.difference(a, b).getbbox()
def dark(im, box=None): h = (im.crop(box) if box else im).histogram(); return sum(h[:250])
def at(x, y): return ks.look().getpixel((x, y))


# Its files -----------------------------------------------------------------------------------------------------------------------------------------------------
def files(): return sorted(glob.glob(DRAWINGS + "/*.draw"))
def newest(): return max(files(), key=os.path.getmtime)


def ops(path=None):                             # what shows in a drawing, worked out from its file
    out, steps, undone, by = [], [], [], {}
    for l in read(path or newest()).splitlines():
        m = re.fullmatch(r"(\d+) (\w)(.*) \.", l)
        if not m: continue
        n, what, rest = int(m[1]), m[2], m[3].strip()
        if what == "a":
            o = dict(re.findall(r"(\w+)=(\S+)", rest.split(" : ")[0])); o["text"] = rest; by[n] = o
            out = out + [o]; steps.append(out); undone = []
        elif what == "d": out = [o for o in out if o is not by[int(rest)]]; steps.append(out); undone = []
        elif what == "c": out = []; steps.append(out); undone = []
        elif what == "k": steps.append(out); undone = []
        elif what == "u": undone.append(steps.pop()); out = steps[-1] if steps else []
        elif what == "r": out = undone.pop(); steps.append(out)
    return out


def saved(n, path=None): return wait(lambda: files() and len(ops(path)) == n, 5)
def conf(): return dict(l.split("=", 1) for l in read(DRAWINGS + "/draw.conf").splitlines() if "=" in l and not l.startswith("recent"))
def recent(): return [l[7:] for l in read(DRAWINGS + "/draw.conf").splitlines() if l.startswith("recent=")]


def journal(list_, about="", high=1448):                   # the file of a drawing. list_: (tool, style, grey, width, opacity, density, spread, points)
    out = ["inktop-draw 1 1072 %d ." % high]
    for n, (tool, style, v, w, opacity, density, spread, points) in enumerate(list_, 1):
        words, x, y = [], 0, 0
        for p in points:
            if p is None: words.append("b 0"); continue
            nx, ny = round(p[0] * 16), round(p[1] * 16)
            words.append("%d %d" % (nx - x, ny - y)); x, y = nx, ny
        out.append("%d a tool=%s style=%s v=%d opacity=%d w=%g density=%d spread=%d mirror=1 places=%d : %s ." % (n, tool, style.replace(" ", "_"), v, opacity, w, density, spread, len(points), " ".join(words)))
    return "\n".join(out) + "\n" + about


def bezier(d, move=lambda x, y: (x, y)):        # an SVG path of M, L, C, S and c as points
    out, cur, last = [], (0, 0), None
    for letter, rest in re.findall(r"([MLCScl])([^A-Za-z]*)", d):
        v = [float(n) for n in re.findall(r"-?\d*\.?\d+", rest)]
        if letter == "M": cur = (v[0], v[1]); out += ([None] if out else []) + [cur]; continue
        step = {"L": 2, "l": 2, "C": 6, "c": 6, "S": 4}[letter]
        for i in range(0, len(v), step):
            p = [(v[i + k] + (cur[0] if letter.islower() else 0), v[i + k + 1] + (cur[1] if letter.islower() else 0)) for k in range(0, step, 2)]
            if letter in "Ll": out.append(p[0]); cur = p[0]; continue
            if letter == "S": p = [(2 * cur[0] - last[0], 2 * cur[1] - last[1])] + p
            a, b, c, e = cur, *p
            for k in range(1, 17):
                t = k / 16; u = 1 - t
                out.append(tuple(u ** 3 * a[j] + 3 * u * u * t * b[j] + 3 * u * t * t * c[j] + t ** 3 * e[j] for j in (0, 1)))
            cur, last = e, c
    return [p and move(*p) for p in out]


def pear():                                     # the drawing on the design's pictures, in our own strokes
    put = lambda x, y: ((x - 20) * 2.16, y * 2.16 + 80 + 327)
    body = "M262 130c-40 4-46 50-58 92c-14 44-62 66-58 130c4 62 62 84 122 82c62-2 116-28 116-88c0-58-44-80-60-124c-14-40-18-96-62-92"
    return [("shade", "Grain", 119, 47, 100, 2, 0, bezier("M170 448L450 446", put)),
            ("shade", "Grain", 204, 118, 100, 3, 0, bezier("M262 168C250 220 205 285 182 340S240 402 270 400S290 260 266 190", put)),
            ("shade", "Grain", 136, 70, 100, 2, 0, bezier("M308 240C340 290 356 320 346 352S290 414 240 412", put)),
            ("shade", "Grain", 68, 40, 100, 2, 0, bezier("M366 320C370 350 340 404 270 420", put)),
            ("pen", "Fineliner", 17, 10.8, 100, 2, 0, bezier(body, put)),
            ("pen", "Fineliner", 17, 10.8, 100, 2, 0, bezier("M262 130c0-24 6-42 20-58M270 100c20-26 50-30 76-20c-14 26-44 36-76 20", put))]


SETTINGS = """tool=%s
grey=%d
used=%s
pen.style=Brush
pen.size=12
marker.size=44
shade.style=Spray
shade.spread=65
drawing=2026-12-28 15.40.12
recent=shade|Grain|36|4|50|2|20
recent=pen|Brush|12|0|100|-|-
recent=shade|Spray|48|8|50|3|65
recent=pen|Fineliner|4|0|100|-|-
recent=marker|Flat|44|10|100|-|-
recent=shade|Lines|40|6|75|1|0
recent=pen|Pencil|8|3|75|-|-
recent=shade|Smooth|60|12|50|-|-
"""


def night(on):
    write(T + "/prop.epdcMode", "Y8INV\n" if on else "Y8\n"); event("winmgr", "nightModeStateChanged 1"); time.sleep(0.9)


# The parts ------------------------------------------------------------------------------------------------------------------------------------------------------------
def look():                                     # the twelve screens of the design, light and dark
    write(DRAWINGS + "/2026-12-28 15.40.12.draw", journal(pear()))
    flower = [("pen", "Fineliner", 17, 14, 100, 2, 0, [(536 + (120 if k % 2 else 40) * math.cos(a) , 560 + (120 if k % 2 else 40) * math.sin(a)) for k, a in enumerate(i * math.pi / 12 for i in range(25))]), ("pen", "Fineliner", 17, 14, 100, 2, 0, [(536, 720), (530, 860), (536, 1120)])]
    write(DRAWINGS + "/2026-12-28 11.05.00.draw", journal(flower))
    waves = [("pen", s, 17, w, 100, 2, 0, wave(100, 400 + 160 * n, 870, 32, 120)) for n, (s, w) in enumerate((("Fineliner", 12), ("Brush", 24), ("Calligraphy", 24), ("Dashes", 10)))]
    write(DRAWINGS + "/2026-12-27 10.00.00.draw", journal(waves))
    now = time.time()
    for n, f in enumerate(reversed(files())): os.utime(f, (now - 10 - 90000 * (n == 2) - 60 * n,) * 2)
    write(DRAWINGS + "/draw.conf", SETTINGS % ("pen", 4, "4 0 9 13"))
    p = open_draw()
    shots = {}

    def shoot(name): time.sleep(0.35); shots.setdefault(name, []).append(picture(name + ("-dark" if len(shots.get(name, [])) else "-light")))
    for mode in (False, True):
        night(mode)
        tap("pen"); shows("box pen") or tap("pen"); shoot("pen")
        tap("marker"); tap("marker"); shoot("marker")
        tap("shade"); tap("shade"); shoot("shade")
        tap("shapes"); tap("shapes"); shoot("shapes")
        tap("recent"); shoot("recent")
        tap("fill"); tap("fill"); shoot("fill")
        tap("eraser"); tap("eraser"); shoot("eraser")
        tap("grey 4"); shoot("grey")
        tap("more"); shoot("more")
        tap("Open"); wait(lambda: not shows(" waits"), 8); time.sleep(0.5); shoot("open"); tap("Back")
        tap("zoom"); tap("Zoom in"); time.sleep(1.2); shoot("zoom"); tap("Move"); tap("Move"); tap("zoom 200 %"); time.sleep(0.6); tap("zoom")
        tap("more"); tap("Full canvas"); shoot("full"); tap("Show the bar")
        tap("pen")
    for name, (a, b) in shots.items():
        y = {"pen": 660, "marker": 640, "shade": 760, "shapes": 680, "recent": 700, "fill": 420, "eraser": 520, "grey": 500, "more": 640, "open": 900, "zoom": TOP, "full": TOP}[name]
        end = {"zoom": 1330, "full": 1330}.get(name, 1448)
        if name == "open": continue
        ok("the sheet is the same in light and dark: " + name, dark(a, (0, y, 1072, end)) > 5000 and not differ(a.crop((0, y, 1072, end)), b.crop((0, y, 1072, end))))
    a, b = shots["grey"]
    inner = lambda n: (int(38 + n % 8 * 126.5) + 14, BAR + 118 + n // 8 * 88 + 14, int(38 + n % 8 * 126.5) + 96, BAR + 118 + n // 8 * 88 + 58)
    ok("the 16 greys have their true tone in both modes", all(i.crop(inner(n)).getextrema() == (n * 17, n * 17) for n in range(16) for i in (a, b)))
    ok("the grey in the bar as well", a.getpixel((536, BAR + 41)) == b.getpixel((536, BAR + 41)) == 68)
    a, b = shots["shade"]
    ok("samples are the same in both modes", all(not differ(a.crop(c), b.crop(c)) and dark(a, c) > 300 for c in ((int(38 + n * 126) + 12, BAR + 126, int(38 + n * 126) + 100, BAR + 176) for n in range(8))))
    a, b = shots["recent"]
    ok("and in Recent", all(not differ(a.crop(c), b.crop(c)) and dark(a, c) > 100 for c in ((60 + 504 * (n % 2), BAR + 140 + n // 2 * 96, 150 + 504 * (n % 2), BAR + 180 + n // 2 * 96) for n in range(8))))
    a, b = shots["open"]
    ok("and the drawings on the page Open", all(not differ(a.crop(c), b.crop(c)) and dark(a, c) > 500 for c in ((60 + 349 * n, BAR + 230, 310 + 349 * n, BAR + 610) for n in range(3))))
    tones = {"light": (0xEE, 0xFF, 0xEE, 0xCC), "dark": (0x22, 0x33, 0x44, 0x66)}
    for i, mode in enumerate(("light", "dark")):
        im = shots["shade"][i]
        ok("the tones of the design, " + mode, (im.getpixel((4, BAR + 60)), im.getpixel((30, BAR + 300)), im.getpixel((190, BAR + 340)), im.getpixel((480, BAR + 340))) == tones[mode])
    ok("it ends", leave(p))


TOOLS = {"pen": ("Fineliner", "Brush", "Pencil", "Calligraphy", "Dashes"), "marker": ("Flat", "Round", "Dry", "Solid"),
         "shade": ("Smooth", "Soft edge", "Grain", "Spray", "Fine dots", "Dots", "Lines", "Crossed")}


def tools():                                    # every tool and style; and what is live under the finger is the same as what is drawn again from the file
    p = open_draw()
    y, n = TOP + 40, 0
    for tool, styles in TOOLS.items():
        for i, s in enumerate(styles):
            option(tool, "style " + s)
            before = sheet()
            grey(0 if tool == "pen" else 10 if tool == "marker" else 4)
            x = 30 + i % 4 * 260
            stroke(wave(x, y + i // 4 * 90 + 20, 200))
            n += 1
            box = differ(before, sheet())
            ok("%s draws, where the finger is" % s, box and x - 60 < box[0] and box[2] < x + 270 and y + i // 4 * 90 - 60 < box[1] + TOP and box[3] + TOP < y + i // 4 * 90 + 130)
        y += (len(styles) + 3) // 4 * 90 + 40
    # fast and long lines, and a touch that does not move
    option("pen", "style Fineliner"); grey(0)
    stroke([(20, 1200), (1050, 1220), (30, 1240), (1040, 1260)], 0.03); dot(500, 1330); n += 2
    ok("a fast line has no gaps", all(min(at(x, 1200 + (x - 20) * 20 // 1030 + d) for d in range(-4, 5)) < 60 for x in range(80, 800, 60)))
    ok("a dot is a dot", at(500, 1330) < 60 and at(512, 1330) > 250)
    # out over the bar and back
    before = sheet(); stroke(line((900, 900), (900, BAR + 40), 30) + line((960, BAR + 40), (960, 900), 30)); n += 1
    ok("a line goes on when the finger comes back from the bar", at(900, 700) < 60 and at(960, 700) < 60 and at(930, TOP + 1) > 250)
    # crossings
    option("marker", "style Flat"); grey(10)
    stroke(line((700, 1330), (900, 1330))); stroke(line((800, 1270), (800, 1400))); n += 2
    ok("where Flat crosses, it is darker", at(800, 1330) < at(730, 1330) - 30 and at(730, 1330) == 170)
    now = sheet(); picture("every-style")
    ok("all of it is in the file", saved(n))
    ok("it ends", stop(p)); p = open_draw()
    ok("opened again, every pixel is the same", not differ(now, sheet()))
    w = [float(o["w"]) for o in ops() if o["tool"] == "marker"]
    ok("tools remember their own size", set(w) == {44.0})
    # erasers
    tap("eraser"); before = sheet(); stroke(line((60, 1210), (400, 1215)))
    ok("Spot removes what it touches", at(200, 1213) > 250 and at(700, 1213) < 250)
    tap("undo"); ok("Undo brings it back", not differ(before, sheet()))
    option("eraser", "Erase Whole line"); dot(730, 1330); after = sheet()
    ok("Whole line takes one line, and the other stays", at(730, 1330) > 250 and at(800, 1400) == 170 and at(800, 1330) == 170)
    tap("undo"); ok("and Undo brings it back", not differ(before, sheet()))
    tap("redo"); ok("and Redo takes it again", not differ(after, sheet()))
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


KEEPS = """package.path = "%s/?.lua;%s/ui/?.lua;%s/lib/?.lua"
local ffi, engine = require("ffi"), require("engine")
local W, H = 1072, 1448
local drawn, draw = 0, engine.draw
engine.draw = function(...) drawn = drawn + 1; return draw(...) end
local ui = { screen_size = function() return W, H end, now = function() return 0 end, after = function() end, scale = 1 }
local s = require("sheet")(ui, { width = W, height = H - 60, redraw = function() end, out = function() end }, 88)
local d = { size = { w = W, h = H }, resize = function() end, about = { paper = "plain" }, ops = {}, steps = {}, undone = {} }
function d:add(op) self.ops[#self.ops + 1] = op; self.steps[#self.steps + 1] = { what = "add", op = op }; return self.steps[#self.steps] end
function d:undo() local o = table.remove(self.steps); if o then table.remove(self.ops); self.undone[#self.undone + 1] = o end; return o end
function d:redo() local o = table.remove(self.undone); if o then self.ops[#self.ops + 1] = o.op; self.steps[#self.steps + 1] = o end; return o end
s.set(d); engine.areas(s.flat)
local function now() local out = {}; for n, e in ipairs({ "data", "area", "tint" }) do out[n] = ffi.string(s.flat[e], s.flat.stride * H) end; return out end
local function same(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
local function there_and_back(count, step)          -- how many strokes Undo and Redo drew again, and how many pictures were not exactly as before
    local states, wrong = { now() }, 0
    for n = 1, count do step(n); states[n + 1] = now() end
    drawn = 0
    for n = count, 1, -1 do s.undo(); if not same(now(), states[n]) then wrong = wrong + 1 end end
    local undo = drawn; drawn = 0
    for n = 1, count do s.redo(); if not same(now(), states[n + 1]) then wrong = wrong + 1 end end
    return undo, drawn, wrong
end
local function shade(n, low) s.put({ tool = "shade", style = "Grain", v = 90 + n, opacity = 50, density = 2, spread = 20, mirror = 1, w = 6, shape = { kind = "Oval", x0 = 20, y0 = 20, x1 = 1050, y1 = low or 1420, filled = true, w = 6 } }) end
local function stroke(n)
    local styles = { { "marker", "Flat", 250 }, { "pen", "Brush", 0 }, { "shade", "Grain", 200 }, { "marker", "Dry", 120 } }
    local o = styles[n %% 4 + 1]
    local line = s.begin({ tool = o[1], style = o[2], v = o[3], opacity = 100, w = 30, density = o[1] == "shade" and 2 or nil, spread = o[1] == "shade" and 20 or nil, mirror = 1 })
    for i = 0, 30 do line.add(100 + 28 * i, 150 + n * 45 + 20 * math.sin(i / 4)) end
    line.lift()
end
shade(0, 700)
print(there_and_back(25, function(n) s.fill({ tool = "fill", v = n * 9, opacity = n %% 2 == 0 and 100 or 50, mirror = 1 }, 5, 1440) end))
print(there_and_back(25, stroke))
print(there_and_back(32, function(n) shade(n) end))          -- more than there is room for
"""


def undo():
    p = open_draw()
    states = [sheet()]

    def did(): states.append(sheet())
    stroke(wave(100, 500)); did()
    option("shapes", "style Box"); stroke(line((300, 600), (600, 900))); did()
    option("fill"); grey(11); pour(450, 750); did()
    ok("Fill fills the box, and only that", at(450, 750) == 187 and at(320, 620) == 187 and at(580, 880) == 187 and at(250, 750) > 250 and at(650, 750) > 250)
    tap("eraser"); stroke(line((400, 700), (500, 800))); did()
    tap("more"); tap("Clear"); did()
    ok("Clear empties it", dark(states[-1]) == 0)
    ok("and asks for one full refresh", wait(lambda: read(LOG).count("full refresh") == 1, 3))
    tap("shapes"); stroke(line((200, 1000), (400, 1100))); did()
    good = True
    for want in reversed(states[:-1]): tap("undo"); good = good and not differ(want, sheet())
    ok("Undo goes all the way back, across Clear, Fill and a shape", good)
    before = sheet(); tap("undo"); ok("and stops there", not differ(before, sheet()))
    good = True
    for want in states[1:]: tap("redo"); good = good and not differ(want, sheet())
    ok("Redo goes all the way forward", good)
    tap("undo"); tap("undo"); tap("pen"); stroke(wave(100, 1200)); now = sheet(); tap("redo")
    ok("after a new stroke there is no Redo", not differ(now, sheet()))
    ok("the file says the same", saved(5))
    stop(p, signal.SIGKILL); p = open_draw()
    ok("after a crash everything is there", not differ(now, sheet()))
    tap("more"); tap("Clear"); option("fill"); pour(500, 800)
    im = sheet(); ok("a fill of the empty sheet colours all of it", im.getextrema() == (187, 187))
    option("eraser", "Erase Whole line"); dot(500, 800); ok("Whole line removes a fill", dark(sheet()) == 0)
    # a gap in a line, and soft lines
    option("pen", "style Fineliner"); grey(0)
    stroke(line((300, 500), (700, 500))); stroke(line((700, 500), (700, 900))); stroke(line((700, 900), (300, 900))); stroke(line((300, 900), (300, 511)))
    tap("fill"); grey(12); pour(500, 700)
    ok("Fill does not run out through a small gap", at(500, 700) == 204 and at(200, 700) > 250)
    option("shade", "style Soft edge"); grey(4); option("shapes", "With Shade", "style Oval"); stroke(line((300, 1000), (700, 1300))); option("fill"); grey(9); pour(500, 1150)
    im = sheet(); row = [im.getpixel((x, 1150 - TOP)) for x in range(300, 501)]
    ok("Fill goes under a soft line without a white rim", im.getpixel((500, 1150 - TOP)) == 153 and im.getpixel((200, 1150 - TOP)) > 250 and max(row[20:]) <= 160)
    picture("fills")
    for _ in range(25): stroke(line((100, 1350), (300, 1350), 4))
    steps = lambda: sum(l.endswith(" u .") for l in read(newest()).splitlines()); n = steps()
    for _ in range(25): tap("undo")
    ok("25 quick taps are 25 steps", wait(lambda: steps() == n + 25, 15))          # Draw writes them when it has done them all: only then is the picture looked at
    ok("25 steps back", not differ(im, sheet()))
    write(T + "/keeps.lua", KEEPS % (ROOT + "/apps/draw", ROOT + "/kindle/inktop", ROOT + "/kindle/inktop"))
    out = subprocess.run([os.environ["INKTOP_TEST_LUAJIT"], T + "/keeps.lua"], capture_output=True, text=True); got = out.stdout.split()
    got = [int(g) for g in got]; ok("and every picture is exactly the one that was there: %s %s" % (got, out.stderr[-300:]), len(got) == 9 and got[2::3] == [0, 0, 0])
    ok("25 fills and 25 strokes: Undo and Redo draw no stroke again", len(got) == 9 and got[:2] + got[3:5] == [0, 0, 0, 0])
    ok("32 large shadings, more than there is room for: Undo draws each about once again, not all of them at every step", len(got) == 9 and 0 < got[6] <= 2 * 83 and got[7] <= 32)
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def over():                                     # seen on the Kindle: what was drawn on a filled area did not show
    p = open_draw()
    option("fill"); grey(5); pour(500, 800)
    ok("the sheet is filled", sheet().getextrema() == (85, 85))
    n, wrong = 1, []
    for shade, sign in ((0, -1), (12, 1)):      # darker and lighter than the area
        for tool, styles in TOOLS.items():
            for i, s in enumerate(styles):
                option(tool, "style " + s); grey(shade)
                before = sheet(); y = TOP + 60 + n % 13 * 95
                stroke(line((60 if sign < 0 else 600, y), (460 if sign < 0 else 1000, y))); n += 1
                now = sheet(); box = differ(before, now)
                far = (min if sign < 0 else max)(now.crop(box).getdata()) if box else 85
                if (far - 85) * sign < 30: wrong.append((s, shade, far))
    ok("every pen, marker and shade shows on it, darker and lighter %s" % wrong, not wrong)
    picture("over-a-fill")
    tap("more"); tap("Clear"); option("pen", "style Fineliner"); grey(0); stroke(line((300, 500), (300, 900)))
    option("shapes", "With Pen", "style Box", "Inside Filled"); grey(4); stroke(line((500, 600), (900, 1000))); n = 2
    option("fill"); grey(4); pour(500, 1300)
    option("marker", "style Flat"); grey(12)
    stroke(line((100, 700), (950, 700)))
    ok("a lighter marker has the picked grey on a fill and on a filled shape", at(200, 700) == 204 and at(700, 700) == 204)
    ok("and a black line on the fill stays", at(300, 700) < 20)
    stroke(line((700, 650), (700, 750))); ok("crossing it is darker, as on paper", 155 < at(700, 700) < 170)
    grey(0); stroke(line((800, 1100), (800, 1200))); ok("a darker one is dark", at(800, 1150) == 0)
    now = sheet(); tap("undo"); tap("undo"); tap("redo"); tap("redo"); ok("Undo and Redo keep it", not differ(now, sheet()))
    ok("it is in the file", saved(6)); stop(p); p = open_draw()
    ok("opened again, every pixel is the same", not differ(now, sheet()))
    tap("zoom"); tap("Zoom in"); time.sleep(1.5); tap("marker"); grey(15)
    stroke(line((300, 1000), (800, 1000))); at200 = at(500, 1000); tap("zoom 200 %"); time.sleep(1)
    ok("zoomed in too, and back at 100 %", at200 == 255 and differ(now, sheet()) and sheet().crop(differ(now, sheet())).getextrema()[1] == 255)
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def covers():                                   # a light marker over dark shading and over a dark Solid
    p = open_draw()
    option("shade", "Opacity 100 %"); n = 0
    for i, s in enumerate(TOOLS["shade"] + ("Solid",)):
        option("marker" if s == "Solid" else "shade", "style " + s); grey(1); y = TOP + 70 + i * 90
        stroke(line((100, y), (980, y))); stroke(line((100, y), (980, y))); n += 2
    dark_ones = sheet(); wrong, uneven = [], []
    def box(x0, x1, y): return (x0, y - TOP - 8, x1, y - TOP + 9)
    for style, shade, x in (("Flat", 15, 250), ("Round", 12, 520), ("Flat", 10, 790)):
        option("marker", "style " + style); grey(shade)
        stroke(line((x, TOP + 30), (x, TOP + 840))); n += 1
        im = sheet()
        for i, s in enumerate(TOOLS["shade"] + ("Solid",)):
            low, high = im.crop(box(x - 15, x + 15, TOP + 70 + i * 90)).getextrema()
            if (low, high) != (shade * 17, shade * 17): wrong.append((s, shade, low, high))
    ok("a lighter marker has the picked grey on every shading and on Solid %s" % wrong, not wrong)
    picture("marker-over-shading")
    stroke(line((790, TOP + 30), (790, TOP + 840))); n += 1; im = sheet()
    for i, s in enumerate(TOOLS["shade"] + ("Solid",)):
        low, high = im.crop(box(775, 805, TOP + 70 + i * 90)).getextrema()
        if high - low > 1 or not 105 < low < 120: uneven.append((s, low, high))
    ok("a second one over it is darker, evenly %s" % uneven, not uneven)
    option("shade", "style Smooth"); grey(12); stroke(line((100, 1290), (980, 1290))); option("marker", "style Flat"); grey(6); stroke(line((520, 1240), (520, 1340))); n += 2
    ok("a darker marker still lets light shading through", at(520, 1290) == round(204 * 102 / 255) and at(520, 1250) == 102)
    now = sheet()
    for _ in range(6): tap("undo")
    ok("Undo takes the markers away", not differ(dark_ones, sheet()))
    for _ in range(6): tap("redo")
    ok("and Redo brings them back", not differ(now, sheet()))
    ok("it is in the file", saved(n)); stop(p); p = open_draw()
    ok("opened again, every pixel is the same", not differ(now, sheet()))
    tap("eraser"); option("eraser", "Erase Whole line"); dot(400, TOP + 70); n -= 1; time.sleep(0.3); now = sheet()
    ok("a line taken from below", saved(n)); stop(p); p = open_draw()
    ok("is the same when opened again", not differ(now, sheet()))
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


TRACES = """package.path = "%s/?.lua;%s/ui/?.lua;%s/lib/?.lua"
local ffi, engine = require("ffi"), require("engine")
local W, H, BAR = 1072, 1259, 88
local ui = { screen_size = function() return W, H + BAR end, now = function() return 0 end, after = function() end, scale = 1 }
local s = require("sheet")(ui, { width = W, height = H + BAR, redraw = function() end, out = function() end }, BAR)
s.set({ size = { w = W, h = H }, resize = function() end, about = { paper = "plain" }, ops = {}, steps = {}, undone = {} })
local white = string.rep("\\255", s.flat.stride * H)
local R, last = math.random, nil
math.randomseed(7)
local function left(draws)                  -- how many of the drags leave something behind. draws(n): the shape and its places on the way
    local bad = 0
    for n = 1, 300 do
        local kind, x, y, mirror, places = draws(n)
        local o = s.outline()
        for _, p in ipairs(places) do o.draw({ mirror = mirror, shape = { kind = kind, x0 = x, y0 = y, x1 = p[1], y1 = p[2], w = 6 } }) end
        o.stop(true)
        if ffi.string(s.flat.data, #white) ~= white then bad = bad + 1; engine.wipe(s.flat, engine.whole(s.flat)) end
    end
    return bad
end
print(left(function(n)                      -- as the finger goes in this test, caught at other places each time
    local x, y, places = 60 + n %% 7 * 145, 640 - 189 + n %% 2 * 300, {}
    for i = 1, 6 do local k = (i - R()) / 6; places[i] = { x + 90 * k, y + 150 * k } end
    return n %% 3 == 0 and "Box" or "Oval", x, y, 1, places
end))
print(left(function(n)
    local kinds, places = { "Line", "Arrow", "Box", "Round box", "Oval", "Triangle", "Star" }, {}
    for i = 1, 4 do places[i] = { R(0, W), R(0, H) } end
    return kinds[n %% 7 + 1], R(0, W), R(0, H), ({ 1, 2, 6 })[n %% 3 + 1], places
end))
"""


def shapes():
    write(T + "/traces.lua", TRACES % (ROOT + "/apps/draw", ROOT + "/kindle/inktop", ROOT + "/kindle/inktop"))
    out = subprocess.run([os.environ["INKTOP_TEST_LUAJIT"], T + "/traces.lua"], capture_output=True, text=True); got = out.stdout.split()
    ok("the thin outline of 600 dragged shapes leaves nothing behind: %s %s" % (got, out.stderr[-300:]), got == ["0", "0"])
    p = open_draw()
    option("shade", "style Smooth", "Opacity 100 %"); option("marker"); grey(6)
    n = 0
    for with_ in ("Pen", "Marker", "Shade"):
        option("shapes", "With " + with_)
        for k, kind in enumerate(("Line", "Arrow", "Box", "Round box", "Oval", "Triangle", "Star")):
            for m, (inside, sides) in enumerate((("Empty", "Free"), ("Filled", "Even"))):
                option("shapes", "style " + kind, "Inside " + inside, "Sides " + sides)
                before = sheet()
                x, y = 60 + k * 145, 640 + m * 300
                stroke(line((x, y), (x + 90, y + 150), 6), 0.02)
                now = sheet(); box = differ(before, now); n += 1
                good = box and box[0] > x - 60 and box[2] < x + 210 and box[1] + TOP > y - 60 and box[3] + TOP < y + 215
                if sides == "Even" and kind == "Box": good = good and abs((box[2] - box[0]) - (box[3] - box[1])) <= 2
                if inside == "Filled" and kind in ("Box", "Oval"): good = good and now.getpixel((x + 50, y + 80 - TOP)) == (102 if with_ != "Marker" else 102)
                if inside == "Empty" and kind in ("Box", "Oval") and with_ == "Pen": good = good and now.getpixel((x + 45, y + 75 - TOP)) > 250
                tap("undo"); one = not differ(before, sheet()); n -= 1
                ok("%s with %s, %s, %s; one Undo takes it away" % (kind, with_, inside, sides), good and one)
        if fk.PICTURES: picture("shapes-" + with_)
    option("shapes", "style Box", "With Pen", "Inside Empty", "Sides Free")
    before = sheet(); stroke(line((500, 700), (505, 705), 3)); ok("a drag of less than 8 pixels draws nothing", not differ(before, sheet()))
    tap("more"); tap("Mirror 4"); ks.quick(1066, 1200); time.sleep(0.2)
    grey(0); stroke(line((100, 400), (300, 600))); now = sheet()
    full = Image.new("L", (1072, 1448), 255); full.paste(now, (0, TOP))
    ok("a shape follows Mirror", all(full.getpixel(c) < 60 for c in ((100, 500), (971, 500), (100, 1137), (971, 1137))))
    stroke(wave(200, 800, 150)); ok("a stroke too", dark(sheet(), (680, 780 - TOP, 900, 830 - TOP)) > 100)
    option("eraser", "Erase Whole line"); dot(971, 500); ok("Whole line takes all copies of one", at(100, 500) > 250 and at(971, 500) > 250)
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def recents():
    p = open_draw()
    tap("recent"); ok("at first Recent says that it is empty", wait(lambda: shows("nothing yet"))); ks.quick(1066, 1200); time.sleep(0.2)
    option("shade", "style Dots", "Density Dense", "Opacity 75"); time.sleep(1.6)
    ok("a changed option alone adds nothing", recent() == [])
    tap("shade"); slide("Size", 50, 80); slide("Spread", 40, 100); ks.quick(1066, 1200); grey(5)
    stroke(wave(100, 600)); time.sleep(1.6)
    ok("a drawn stroke does, with every setting", recent() == ["shade|Dots|50|5|75|3|40"])
    grey(0); option("pen", "style Brush"); stroke(wave(100, 700)); option("pen", "style Pencil"); stroke(wave(100, 800))
    tap("shade"); grey(5); stroke(wave(500, 600)); time.sleep(1.6)
    ok("the same look moves to the top and is there once", [r.split("|")[1] for r in recent()] == ["Dots", "Pencil", "Brush"])
    option("shapes", "With Pen"); grey(2); stroke(line((600, 900), (800, 1100))); time.sleep(1.6)
    ok("a shape adds the look of its tool", recent()[0].startswith("pen|Pencil|6|2|"))
    tap("eraser"); stroke(line((600, 900), (610, 1100))); option("fill"); pour(700, 1000); time.sleep(1.6)
    ok("Eraser and Fill are not in it", len(recent()) == 4)
    option("pen", "style Fineliner"); tap("grey 2"); tap("grey 0"); ks.quick(1066, 1200)
    tap("recent"); tap("recent Dots 50, Dense, spread 40, 75 % 5")
    ok("a tap closes the box and selects the tool, the grey follows", wait(lambda: shows("free\tshade lit", "free\tgrey 5") and not shows("box recent")))
    stroke(wave(500, 1200)); time.sleep(1.6)
    o = ops()[-1]
    ok("and brings back every setting", (o["tool"], o["style"], o["w"], o["v"], o["opacity"], o["density"], o["spread"]) == ("shade", "Dots", "50", "85", "75", "3", "40"))
    tap("recent"); ok("the present one is marked", shows("recent Dots 50, Dense, spread 40, 75 % 5 on")); ks.quick(1066, 1200); time.sleep(0.2)
    tap("pen")
    for n in range(1, 13):
        tap("pen"); tap("Size more"); ks.quick(1066, 1200); time.sleep(0.12); stroke(wave(100, 400 + 60 * n))
    time.sleep(1.6)
    ok("the 13th pushes out the oldest: 12 stay", len(recent()) == 12 and recent()[0].startswith("pen|Fineliner|18|") and recent()[-1].startswith("pen|Fineliner|7|"))
    before = recent(); ok("it ends", leave(p)); p = open_draw(); tap("recent")
    ok("the list is there after a restart, and the tool and grey", shows("recent Fineliner 18, 100 % 5 on", "recent Fineliner 7, 100 % 5") and recent() == before)
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def width(im, y, x0, x1): return sum(255 - im.getpixel((x, y - TOP)) for x in range(x0, x1)) / 255          # of an upright black line


def zoom():
    p = open_draw()
    tap("pen"); slide("Size", 10, 80); ks.quick(1066, 1200); time.sleep(0.2)
    stroke(line((400, 500), (400, 1300))); one = sheet()
    ok("size 10 is 10 wide at 100 %", abs(width(one, 900, 380, 420) - 10) < 0.6)
    tap("zoom"); ok("Zoom shows its control", wait(lambda: shows("Zoom in", "zoom 100 %")))
    for z, x in ((200, 640), (400, 800)):
        tap("Zoom in"); ok("%d %%" % z, wait(lambda: shows("zoom %d %%" % z))); time.sleep(1.2)
        ok("and one full refresh", read(LOG).count("full refresh") == {200: 1, 400: 2}[z])
        before = sheet(); stroke(line((x, 500), (x, 1300))); im = sheet()
        ok("the size is what is under the finger", abs(width(im, 900, x - 20, x + 20) - 10) < 0.6)
    cx, cy = 536, (1448 + TOP) / 2
    tap("zoom 400 %"); time.sleep(1.2); im = sheet()
    ok("a tap on the number goes back to 100 %", shows("zoom 100 %"))
    ok("the first line is as it was", not differ(one.crop((380, 0, 420, 1000)), im.crop((380, 0, 420, 1000))))
    for z, x in ((2, 640), (4, 800)):
        real = cx + (x - cx) / z                # the middle of the sheet stays in the middle
        near = [(x2, 255 - im.getpixel((x2, 900 - TOP))) for x2 in range(int(real) - 8, int(real) + 9)] if z == 4 else [(x2, 255 - im.getpixel((x2, 900 - TOP))) for x2 in range(int(real) - 5, int(real) + 6)]
        total = sum(v for _, v in near) / 255; middle = sum((x2 + 0.5) * v for x2, v in near) / max(1, sum(v for _, v in near))
        ok("drawn at %d00 %%: in its place, and %g wide" % (z, 10 / z), abs(middle - real) < 0.6 and abs(total - 10 / z) < 0.4)
    ok("the file has the exact width", saved(3) and [o["w"] for o in ops()] == ["10", "5", "2.5"])
    tap("undo"); tap("undo"); ok("Undo at 100 % takes away what was drawn zoomed in", not differ(one.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100)))); tap("redo"); tap("redo")
    # everything at 200 %, then the same from the file
    tap("Zoom in"); time.sleep(1.0)
    option("shade", "style Lines"); grey(4); stroke(wave(200, 700)); option("shapes", "style Star", "With Pen"); stroke(line((300, 900), (500, 1100)))
    tap("eraser"); stroke(line((250, 650), (300, 760))); here = sheet()
    ok("the control stays while zoomed in", shows("Zoom in"))
    tap("undo"); tap("undo"); tap("undo"); tap("redo"); tap("redo"); tap("redo"); ok("Undo and Redo while zoomed in", not differ(here, sheet()))
    tap("Move"); before = sheet(); stroke(line((800, 900), (600, 700), 10), 0.02); time.sleep(1.2); im = sheet()
    ok("Move moves the sheet and draws nothing", saved(6) and ImageChops.difference(before.crop((420, 420, 1000, 900)), im.crop((220, 220, 800, 700))).getextrema()[1] <= 1)          # it is drawn again there: rounding may be one grey of 255 off
    tap("zoom 200 %"); time.sleep(1.2); tap("Move"); before = sheet(); stroke(line((800, 500), (800, 900), 10), 0.02); time.sleep(0.6)
    ok("at 100 % a new drawing is all there, so Move moves nothing", not differ(before.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))) and saved(6))
    ok("it ends", leave(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def photo(path, size=(600, 800)):
    im = Image.new("RGB", size, "white"); im.paste((0, 0, 0), (100, 100, size[0] - 100, size[1] // 2)); os.makedirs(os.path.dirname(path), exist_ok=True); im.save(path)


def more():
    photo(US + "/pictures/house.png")
    p = open_draw()
    stroke(wave(200, 600)); tap("more"); tap("Save")
    ok("Save says so", wait(lambda: shows("message Saved in Drawings"), 10)); picture("saved")
    pngs = lambda: sorted(glob.glob(PICTURES + "/*"))
    ok("there is one PNG as large as the sheet, without an empty strip", len(pngs()) == 1 and Image.open(pngs()[0]).size == (1072, HIGH))
    ok("with exactly what the sheet shows", not differ(Image.open(pngs()[0]).convert("L").crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))))
    first = pngs()[0]
    before = sheet(); stroke(wave(200, 800)); ok("the message goes at the next touch", not shows("message"))
    tap("more"); tap("Save"); wait(lambda: shows("message Saved in Drawings"), 10)
    ok("saving again replaces its own picture", pngs() == [first] and dark(Image.open(first).convert("L"), (0, 760 - TOP, 1072, 850 - TOP)) > 200)
    os.rename(first, PICTURES + "/renamed.png"); tap("more"); tap("Save"); wait(lambda: len(pngs()) == 2, 10); time.sleep(0.5)
    ok("a picture that was renamed is left alone, and made anew", len(pngs()) == 2 and first in pngs())
    write(first, b"somebody else's"); tap("more"); tap("Save"); wait(lambda: len(pngs()) == 3, 10); time.sleep(0.5)
    ok("a file of another one with its name is never replaced", read(first) == "somebody else's" and len(pngs()) == 3)
    # Paper
    tap("more"); tap("Paper Dots"); tap("Save"); ok("with paper, Save asks", wait(lambda: shows("Only the drawing", "With paper"))); picture("question")
    tap("With paper"); wait(lambda: shows("message Saved"), 10); time.sleep(0.4)
    im = Image.open(max(pngs(), key=os.path.getmtime)).convert("L"); ok("the paper is in the picture", dark(im, (700, 900 - TOP, 1000, 1300 - TOP)) > 300)
    tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); ok("and it asks only once", not shows("Only the drawing"))
    tap("eraser"); before = sheet(); stroke(line((700, 900), (900, 1100))); ok("paper is not erased", not differ(before.crop((600, 600, 1000, 1000)), sheet().crop((600, 600, 1000, 1000)))); tap("undo")
    tap("more"); tap("Paper Grid"); tap("zoom"); tap("Zoom in"); time.sleep(0.8); picture("grid-200"); ok("paper is there when zoomed in too", dark(sheet(), (700, 900, 1000, 1200)) > 2000); tap("zoom 200 %"); time.sleep(0.6); tap("zoom")
    for kind in ("Lines", "Grid", "Plain"): tap("more"); tap("Paper " + kind); ks.quick(1066, 1200); time.sleep(0.3); picture("paper-" + kind)
    ok("plain is white again", dark(sheet(), (700, 900, 1000, 1200)) == 0)
    # Trace
    tap("more"); tap("Trace a photo"); ok("Trace shows the pictures of the Gallery", wait(lambda: shows("photo " + US + "/pictures/house.png true"), 10)); picture("trace")
    tap("photo " + US + "/pictures/house.png true"); wait(lambda: at(536, 600) < 200, 8); time.sleep(0.3); picture("traced")
    ok("the photo lies faint below the sheet", 140 < at(536, 600) < 200)
    tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); time.sleep(0.4)
    ok("and is never in the picture", Image.open(max(pngs(), key=os.path.getmtime)).convert("L").getpixel((536, 600 - TOP)) == 255)
    # Copy
    first = newest(); text, shown = read(first), sheet()
    tap("more"); tap("Mirror 2"); tap("Copy"); wait(lambda: len(files()) == 2); time.sleep(0.8)
    second = next(f for f in files() if f != first); text = read(first)
    ok("Copy opens a second drawing that looks the same, with its mirror", len(ops(second)) == len(ops(first)) == 2 and not differ(shown.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))) and "m mirror 2" in read(second))
    count = len(pngs()); before = sheet(); tap("undo"); ok("it starts with an empty Undo", not differ(before.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))) and not shows("message"))
    tap("pen"); stroke(wave(200, 1100)); option("eraser", "Erase Whole line"); dot(200, 600); time.sleep(1.6)
    ok("changing the copy leaves the first alone", read(first) == text and len(ops(second)) == 2 and ops(second)[1]["mirror"] == "2")
    ok("the copy has no picture before its own Save", "m picture" not in read(second) and len(pngs()) == count)
    # New, Open, Delete
    tap("more"); tap("New"); ok("New is empty", dark(sheet()) == 0); ok("and leaves no file until something is drawn", len(files()) == 2)
    tap("more"); tap("Open"); wait(lambda: not shows(" waits"), 8); one = os.path.basename(first)[:-5]
    ok("Open shows both", shows("drawing " + one) and read(T + "/trace").count("\tdrawing ") == 2); picture("open-two")
    tap("drawing " + one); time.sleep(0.8); ok("a tap opens it", not differ(shown.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))))
    tap("more"); tap("Open"); time.sleep(0.4); two = os.path.basename(second)[:-5]
    hold("drawing " + two); ok("a long press selects one", wait(lambda: shows("drawing " + two + " on")))
    tap("Delete"); ok("Delete asks first", wait(lambda: shows("Keep it"))); picture("delete"); tap("Keep it"); ok("Keep it keeps it", len(files()) == 2)
    tap("Delete"); tap("Delete"); time.sleep(0.5); ok("Delete deletes", files() == [first]); tap("Back")
    count = len(pngs()); tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); time.sleep(0.3); own = max(pngs(), key=os.path.getmtime); count = len(pngs())
    tap("more"); tap("Open"); time.sleep(0.4); tap("Delete"); ok("a drawing with a picture asks about it too", wait(lambda: shows("Delete its picture too"))); tap("Delete its picture too"); time.sleep(1.0)
    ok("and then both are gone", files() == [] and len(pngs()) == count - 1 and own not in pngs())
    tap("Back"); tap("more"); tap("Trace a photo"); time.sleep(0.5); tap("Back"); ok("the sheet is empty", wait(lambda: shows("free\tsheet")) and dark(sheet(), (0, 0, 1072, 1100)) == 0)
    # Full canvas hides only our own bar
    tap("pen"); grey(0); stroke(line((100, 700), (300, 700))); stroke(line((100, TOP + 4), (600, TOP + 4))); here = sheet()
    tap("more"); tap("Full canvas"); wait(lambda: shows("Show the bar")); picture("full")
    ok("in Full canvas the sheet stays where it is, with plain grey in place of the bar", not differ(here.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))) and ks.look().crop((0, BAR, 1072, TOP)).getextrema() == (0xCC, 0xCC))
    stroke(line((100, BAR + 30), (600, BAR + 30))); ok("and the strip takes no strokes", ks.look().crop((0, BAR, 1072, TOP)).getextrema() == (0xCC, 0xCC) and saved(2))
    tap("Show the bar"); wait(lambda: shows("free\tpen")); ok("the bar comes back", at(300, BAR + 60) == 0xEE)
    tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); time.sleep(0.4)
    ok("the picture begins where the sheet does", Image.open(max(pngs(), key=os.path.getmtime)).convert("L").getpixel((300, 4)) < 60)
    tap("more"); tap("Close"); ok("Close closes", closed(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def trouble():
    long = [("pen", "Fineliner", 0, 3, 100, 2, 0, wave(100, 300, 800, 20, 9000))]          # larger than what this test writes elsewhere: the limit below counts for every file
    write(DRAWINGS + "/2026-12-28 10.00.00.draw", journal(long)); p = open_draw()
    stroke(wave(200, 500)); ok("the strokes save themselves", saved(2)); path = newest(); size = os.path.getsize(path)
    os.sync()
    subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=%d:unlimited" % (size + 20)], check=True)
    stroke(wave(200, 600)); ok("a full drive: it says that it is not saved", wait(lambda: shows("message Not saved: the drive is full."), 4)); picture("not-saved")
    ok("and the file is not torn", os.path.getsize(path) == size)
    stroke(wave(200, 700)); stroke(line((60, 1380), (600, 1380)))
    ok("drawing goes on, also below the message, which stays", dark(sheet(), (200, 640 - TOP, 460, 760 - TOP)) > 200 and shows("message Not saved"))
    tap("more"); tap("Copy"); time.sleep(0.3); ok("no copy then", len(files()) == 1 and shows("message Not"))
    tap("more"); tap("New"); time.sleep(0.3); ok("and the drawing is not left", dark(sheet(), (200, 440 - TOP, 460, 560 - TOP)) > 200)
    now = sheet()
    subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=unlimited:unlimited"], check=True)
    stroke(line((900, 500), (900, 600))); ok("when there is room again, all of it is written", saved(6) and wait(lambda: not shows("message"), 3))
    computer(True); stroke(wave(500, 900)); ok("a computer has the drive: it says so", wait(lambda: shows("message Not saved: a computer has the drive."), 4)); ok("and nothing is written", len(ops(path)) == 6)
    now = sheet(); computer(False); ok("when it is ejected, it is written by itself", saved(7) and wait(lambda: not shows("message"), 3))
    # locked while the finger draws
    ks.finger(200, 1000, 1); [ks.move(200 + 20 * i, 1000) for i in range(10)]; lock(True); time.sleep(0.6)
    ok("locked while drawing: the line is kept", saved(8)); ks.finger(380, 1000, 0); lock(False); time.sleep(0.8)
    stroke(line((200, 1100), (500, 1100))); ok("and afterwards it draws on", saved(9))
    # a line that was cut off in the file
    now = sheet(); stop(p, signal.SIGKILL)
    with open(path, "a") as f: f.write("99 a tool=pen style=Fineliner v=0 opacity=100 w=6 mirror=1 places=9 : 160 160 5")
    p = open_draw(); ok("a line that was cut off is left out, the rest is there", not differ(now, sheet()))
    stroke(line((900, 700), (900, 800))); ok("and new ones follow", saved(10) and "places=9 : 160 160 5" not in read(path))
    now = sheet(); os.kill(pid(), signal.SIGSTOP); os.kill(pid(), signal.SIGCONT)
    ok("Home leaves without a question, and opens Inktop's home", leave(p))
    p = open_draw(); ok("Draw opens where it was", not differ(now, sheet()))
    ks.X.XSync(ks.d, 0)
    # a second finger
    ks.finger(200, 1200, 1); ks.move(220, 1200); ks.button(2, 1); ks.move(800, 1300); ks.button(2, 0); [ks.move(240 + 20 * i, 1200) for i in range(5)]; ks.finger(320, 1200, 0)
    ok("only the first finger counts", at(500, 1250) > 250 and at(260, 1200) < 60)
    ok("it ends", stop(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def leaving():                                  # the house and Close when the strokes cannot be saved; and a Save that fails
    asks = lambda: shows("Try again", "Stay", "Leave anyway")
    p = open_draw(); stroke(wave(200, 500)); saved(1); path = newest()
    computer(True); time.sleep(0.3); stroke(wave(200, 700)); now = sheet(); tap("home"); ok("a computer has the drive: the house asks", wait(asks, 4) and p.poll() is None and shows("question Not saved")); picture("leaving")
    tap("Stay"); ok("Stay: the page is as before", wait(lambda: not asks(), 3) and p.poll() is None and not differ(now.crop((0, 0, 1072, 900)), sheet().crop((0, 0, 1072, 900))))
    tap("more"); tap("Close"); ok("Close asks too", wait(asks, 4) and p.poll() is None)
    tap("Try again"); time.sleep(0.5); ok("Try again asks again while it cannot be saved", asks() and p.poll() is None and len(ops(path)) == 1)
    ks.quick(500, 900); ok("a touch beside it is Stay", wait(lambda: not asks(), 3) and p.poll() is None and not differ(now.crop((0, 0, 1072, 900)), sheet().crop((0, 0, 1072, 900))))
    tap("more"); tap("Close"); wait(asks, 4); computer(False, tell=False); tap("Try again"); ok("Try again leaves once it is saved, with every stroke", closed(p) and len(ops(path)) == 2)
    p = open_draw(); stroke(wave(200, 900)); tap("more"); tap("Close"); ok("otherwise it does not ask, not even when nothing is written yet", closed(p) and len(ops(path)) == 3)
    write(path, journal([("pen", "Fineliner", 0, 3, 100, 2, 0, wave(100, 300, 800, 20, 9000))] * 3))          # large, as in trouble()
    p = open_draw(); subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=%d:unlimited" % (os.path.getsize(path) + 20)], check=True); stroke(wave(200, 1100))
    tap("more"); tap("Close"); ok("a full drive: it asks", wait(asks, 4) and p.poll() is None); tap("Leave anyway"); ok("Leave anyway leaves, and the file is whole", closed(p) and len(ops(path)) == 3)
    # Save
    p = open_draw(); subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=1000000:unlimited"], check=True)          # room for the strokes, not for the picture
    failed = lambda: shows("message Not saved"); tap("more"); tap("Save"); ok("a Save that fails says so", wait(failed, 8)); time.sleep(5); ok("and after 5 seconds it still does", failed())
    stroke(wave(500, 300)); tap("pen"); tap("undo"); time.sleep(1.6); ok("also after a touch, a tap on the bar, and when the strokes are saved", failed())
    subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=unlimited:unlimited"], check=True); tap("more"); tap("Save"); ok("until it is saved", wait(lambda: shows("message Saved in Drawings"), 10) and len(glob.glob(PICTURES + "/*")) == 1)
    tap("marker"); ok("a tap on the bar takes a passing message away", wait(lambda: not shows("message"), 1))
    computer(True); time.sleep(0.3); stroke(wave(500, 1200)); tap("more"); tap("Save"); wait(failed, 4); computer(False); saved(4); time.sleep(1); ok("Save without the drive: when only the strokes are saved later, it stays", failed())
    tap("more"); tap("Save"); ok("until the picture is there too", wait(lambda: shows("message Saved in Drawings"), 10)); time.sleep(4.5); ok("then nothing is left of it", not shows("message"))
    # the parts of a row take the touch over 68 px
    tap("more"); y = next(int(float(l[3])) for l in trace() if l[1].startswith("Paper Dots")) + BAR; x = next(int(float(l[2])) for l in trace() if l[1].startswith("Paper Dots"))
    ks.quick(x, y - 33); ok("a choice takes a touch at its upper edge", wait(lambda: shows("Paper Dots on"), 2)); tap("Paper Plain"); wait(lambda: shows("Paper Plain on"), 2); ks.quick(x, y + 33); ok("and at its lower edge", wait(lambda: shows("Paper Dots on"), 2)); tap("Paper Plain")
    # last, because the house opens the home, which then writes the trace
    ks.quick(1066, 1200); computer(True); time.sleep(0.3); stroke(wave(500, 1300)); tap("home"); wait(asks, 4); n = len(ops(path)); computer(False, tell=False); tap("Try again")
    ok("the house, then Try again: it leaves with every stroke", closed(p) and len(ops(path)) == n + 1); ok("nothing went wrong", "stack traceback" not in read(LOG))


OUTSIDE = """package.path = "%s/?.lua;%s/ui/?.lua;%s/lib/?.lua"
local W, H = 107, 145
local ui = { screen_size = function() return W, H end, now = function() return 0 end, after = function() end, scale = 1 }
local win = { width = W, height = H - 10, redraw = function() end, out = function() end }
local BAR = 9
local s = require("sheet")(ui, win, BAR)
s.window(W, H - 10)
s.set({ size = { w = W, h = H }, resize = function() end, about = { paper = "plain" }, ops = {}, steps = {}, undone = {} })
local bad, holes, n = 0, 0, 0
local seen
local p = { grey = function(_, data, stride, fx, fy, x, y, w, h)
    if w <= 0 or h <= 0 or fx < 0 or fy < 0 or fx + w > W or fy + h > H then bad = bad + 1 end
    seen = seen + w * h
end, box = function(_, x, y, w, h) seen = seen + w * h end }
for _, ox in ipairs({ -5000, -106, -3, 0, 7, 106, 107, 5000 }) do for _, oy in ipairs({ -5000, -144, -11, -10, 0, 9, 134, 145, 5000 }) do
    for _, i in ipairs({ { x = 0, y = 9, w = W, h = H - 19 }, { x = 5, y = 20, w = 50, h = 60 }, { x = 0, y = 9, w = W, h = H + 40 } }) do
        s.ox, s.oy, seen, n = ox, oy, 0, n + 1
        s.paint(p, i)
        if seen ~= i.w * i.h then holes = holes + 1 end
    end
end end
print(n, bad, holes)
"""


def canvas():                                   # Move, then Full canvas
    write(T + "/outside.lua", OUTSIDE % (ROOT + "/apps/draw", ROOT + "/kindle/inktop", ROOT + "/kindle/inktop"))
    out = subprocess.run([os.environ["INKTOP_TEST_LUAJIT"], T + "/outside.lua"], capture_output=True, text=True); got = out.stdout.split()
    ok("wherever the sheet stands, nothing outside the picture is read, and every point is drawn once: %s %s" % (got, out.stderr[-300:]), len(got) == 3 and int(got[0]) > 100 and got[1:] == ["0", "0"])
    old = [("pen", "Fineliner", 0, 8, 100, 2, 0, line((100, 30), (900, 30))), ("pen", "Brush", 0, 20, 100, 2, 0, wave(200, 600, 600)), ("shade", "Grain", 68, 60, 100, 2, 0, wave(100, 1300, 800))]
    path = DRAWINGS + "/2026-12-28 10.00.00.draw"; write(path, journal(old)); p = open_draw(); here = sheet()
    ok("an old drawing stands where it was: its top is under the bars", abs(first_dark(here) - (600 - 24 - TOP)) < 14)
    down = lambda: stroke(line((800, 500), (800, 900), 10), 0.02)
    tap("zoom"); tap("Move"); down(); time.sleep(0.6); im = sheet(); picture("old-top")
    ok("Move reaches its hidden top, and not further", abs(first_dark(im) - 26) < 2 and not differ(here.crop((0, 0, 1072, 900)), im.crop((0, TOP, 1072, 900 + TOP))))
    tap("more"); tap("Full canvas"); wait(lambda: shows("Show the bar")); time.sleep(0.4)
    ok("in Full canvas it stays there", not differ(im.crop((0, 0, 1072, 1050)), sheet().crop((0, 0, 1072, 1050))))
    tap("Move"); stroke(line((800, 900), (800, 500), 10), 0.02); time.sleep(0.5); low = sheet(); down(); time.sleep(0.5); picture("old-full")
    ok("and there Move reaches it too", not differ(here.crop((0, 0, 1072, 1050)), low.crop((0, 0, 1072, 1050))) and not differ(im.crop((0, 0, 1072, 1050)), sheet().crop((0, 0, 1072, 1050))))
    tap("Move"); stroke(line((500, TOP + 90), (900, TOP + 90))); ok("a line comes where the finger is", at(700, TOP + 90) < 60 and saved(4, path) and ops(path)[-1]["text"].split(" : ")[1].split()[1] == str(90 * 16))
    tap("undo") if shows("free\tundo") else None; tap("Show the bar"); wait(lambda: shows("more")); tap("undo"); tap("zoom"); time.sleep(0.5); ok("and it goes home again", not differ(here.crop((0, 0, 1072, 1050)), sheet().crop((0, 0, 1072, 1050))))
    tap("zoom"); tap("Zoom in"); time.sleep(1); tap("Move") if not shows("Move on") else None; down(); down(); down(); time.sleep(1.2)
    ok("zoomed in, its upper edge is at that of the sheet", abs(first_dark(sheet()) - 26 * 2) < 4)
    tap("Move"); tap("zoom 200 %"); time.sleep(0.6); tap("zoom")
    # old and new in turn, each in its own size
    pixels = lambda: Image.open(max(glob.glob(PICTURES + "/*"), key=os.path.getmtime)).convert("L")
    def save(): tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); time.sleep(0.3); return pixels()
    one = save(); ok("the old one is saved in its size, with its top", one.size == (1072, 1448) and one.getpixel((500, 30)) < 20 and not differ(one.crop((0, TOP, 1072, 1300)), here.crop((0, 0, 1072, 1300 - TOP))))
    tap("more"); tap("New"); time.sleep(0.5); tap("more"); tap("Mirror 4"); ks.quick(1066, 1200); time.sleep(0.2); stroke(wave(200, TOP + 100)); ok("the new one has its own", saved(1) and read(newest()).startswith("inktop-draw 1 1072 %d .\n" % HIGH)); new_path = newest()
    im = sheet(); ok("its mirror has the middle of its own sheet", not differ(im.crop((0, 0, 1072, 300)).transpose(Image.FLIP_LEFT_RIGHT).crop((20, 60, 1050, 140)).point(lambda v: 0 if v < 128 else 255), im.crop((20, 60, 1050, 140)).point(lambda v: 0 if v < 128 else 255)) and im.crop((0, HIGH - 140, 1072, HIGH - 60)).getextrema()[0] < 20)
    option("fill"); grey(8); pour(536, 700); two = save(); ok("Fill reaches every edge, and the picture has no empty strip", two.size == (1072, HIGH) and {two.getpixel(c) for c in ((2, 2), (1069, 2), (2, HIGH - 3), (1069, HIGH - 3))} == {136})
    tap("more"); tap("Open"); wait(lambda: not shows(" waits"), 8); time.sleep(0.4); picture("old-and-new"); tap("drawing 2026-12-28 10.00.00"); time.sleep(0.8)
    ok("back in the old one, nothing has moved", not differ(here.crop((0, 0, 1072, 1050)), sheet().crop((0, 0, 1072, 1050))) and not differ(one, save()))
    tap("more"); tap("Mirror 4"); ks.quick(1066, 1200); time.sleep(0.2); tap("pen"); stroke(line((300, 800), (400, 800))); im = sheet(); ok("its mirror has the middle of the old sheet", im.getpixel((350, 648 - TOP)) == im.getpixel((722, 648 - TOP)) == 136); tap("undo")
    option("fill"); grey(8); pour(536, 800); im = save(); ok("Fill reaches its hidden top", im.getpixel((5, 5)) == 136); tap("undo"); tap("more"); tap("Mirror Off"); ks.quick(1066, 1200)
    photo(US + "/pictures/tall.png", (1072, 1448)); tap("more"); tap("Trace a photo"); wait(lambda: shows("photo " + US + "/pictures/tall.png true"), 10); tap("photo " + US + "/pictures/tall.png true"); wait(lambda: shows("free\tsheet") and at(95, 400) == 255 and at(110, 400) < 200, 8); time.sleep(0.3)
    picture("tall"); ok("a photo to trace fits the old sheet", at(536, 660) < 200 and at(536, 730) == 255 and at(110, 400) < 200 and at(95, 400) == 255)
    tap("more"); tap("Open"); wait(lambda: not shows(" waits"), 8); tap("drawing " + os.path.basename(new_path)[:-5]); time.sleep(0.8); ok("and the new one as it was", not differ(two, save()))
    ok("it ends", stop(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def size():                                     # the window gets shorter once, at the start: before the first stroke, and after it
    full = lambda: ks.look()
    p = open_draw(False); time.sleep(0.4); ks.shrink(); time.sleep(0.6); stroke(line((100, TOP + 3), (900, TOP + 3)))
    ok("untouched, it has the size of the page below the bar", saved(1) and read(newest()).startswith("inktop-draw 1 1072 %d .\n" % HIGH) and ops()[0]["text"].split(" : ")[1].split()[1] == "48")
    ok("it ends", stop(p)); [os.remove(f) for f in files()]; os.remove(DRAWINGS + "/draw.conf")
    p = open_draw(False); time.sleep(0.4); stroke(wave(200, 600)); before = full(); ks.shrink(); time.sleep(0.6)
    ok("after the first stroke: what was drawn stays where the finger was", not differ(before.crop((0, 400, 1072, 1400)), full().crop((0, 400, 1072, 1400))))
    stroke(line((600, 900), (900, 900))); ok("and the next one comes where the finger is", at(750, 900) < 60)
    ok("the file has the size that the sheet had then", saved(2) and read(newest()).startswith("inktop-draw 1 1072 1360 .\n")); now = sheet(); stop(p); p = open_draw(); ok("opened again it is the same", not differ(now, sheet()))
    tap("more"); tap("New"); time.sleep(0.4); stroke(wave(200, 600)); ok("a new one has the size of now", saved(1) and read(newest()).startswith("inktop-draw 1 1072 %d .\n" % HIGH)); ok("it ends", stop(p)); [os.remove(f) for f in files()]; os.remove(DRAWINGS + "/draw.conf")
    # the window gets shorter while the first line is drawn
    p = open_draw(False); time.sleep(0.4); ks.finger(200, 700, 1); [ks.move(200 + 20 * i, 700) for i in range(10)]; ks.shrink(); time.sleep(0.4); [ks.move(400 + 20 * i, 700) for i in range(10)]; ks.finger(580, 700, 0); time.sleep(0.3)
    ok("shorter in the middle of the first line: it is one straight line", saved(1) and all(at(x, 700) < 60 for x in range(210, 570, 20)) and dark(sheet(), (0, 720 - TOP, 1072, 1150)) == 0)
    ok("it ends", stop(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def first_dark(im):                             # the first row with something drawn
    for y in range(im.height):
        if im.crop((0, y, 1072, y + 1)).getextrema()[0] < 60: return y
    return -1


def memory(): return {k: int(v) for k, v in re.findall(r"(Vm\w+|Rss\w+):\s+(\d+)", read("/proc/%d/status" % pid()))}


CROPS = r"""package.path = "%s/?.lua;%s/lib/?.lua"
local ffi = require("ffi")
local drive = {}                             -- the files
package.preload.kindle = function() return { read = function(path) return drive[path:match("[^/]*$")] end } end
package.preload.fs = function() return { look = function() end } end
package.preload.places = function() return { DRAWINGS = "/d", drawing = function(what, name, text) drive[name] = (what == "add" and drive[name] or "") .. text; return true end } end
local engine, doc = require("engine"), require("doc")
local W, H = 536, 724
math.randomseed(tonumber(arg[1])); local R = math.random
local ui = { screen_size = function() return W, H end, now = function() return 0 end, after = function() end, scale = 1 }
local s = require("sheet")(ui, { width = W, height = H, redraw = function() end, out = function() end }, 44)
local d = doc.new({ w = W, h = H }, "one"); d.loose = nil; s.set(d)
local bad, did = {}, {}
local function wrong(what) bad[what] = (bad[what] or 0) + 1 end
local function look(l) return ffi.string(l.data, l.stride * H) end
local function anew(x) local l = engine.layer(W, H); for _, op in ipairs(x.ops) do engine.draw(op, l, x.size) end; return look(l) end
local function key() local c = d.crop; return look(s.flat) .. (c and table.concat({ c.x, c.y, c.w, c.h }, " ") or "") end
local function outside(a, b, c)              -- is anything else than the crop another one?
    if not c then return false end
    for y = 0, H - 1 do
        local r = y * s.flat.stride
        if y < c.y or y >= c.y + c.h then if a:sub(r + 1, r + W) ~= b:sub(r + 1, r + W) then return true end
        elseif a:sub(r + 1, r + c.x) ~= b:sub(r + 1, r + c.x) or a:sub(r + c.x + c.w + 1, r + W) ~= b:sub(r + c.x + c.w + 1, r + W) then return true end
    end
end
local LINES = { { "pen", "Brush" }, { "pen", "Fineliner" }, { "pen", "Calligraphy" }, { "marker", "Flat" }, { "marker", "Dry" }, { "marker", "Solid" }, { "shade", "Grain" }, { "shade", "Soft edge" }, { "shade", "Dots" }, { "spot" } }
local MIRRORS = { 1, 2, 4, 6, 12 }
local function new_op()
    local l = LINES[R(#LINES)]
    return { tool = l[1], style = l[2], v = l[1] == "spot" and 255 or R(0, 12) * 17, opacity = 25 * R(4), w = R(4, 60), density = l[1] == "shade" and 2 or nil, spread = l[1] == "shade" and 20 or nil, mirror = MIRRORS[R(5)] }
end
local acts = {
    line = function() local st, x, y = s.begin(new_op()), R(0, W), R(0, H); for n = 1, 12 do x, y = x + R(-60, 60), y + R(-60, 60); if s.on(x - s.ox, y - s.oy + 44) or not d.crop then st.add(x, y) else st.away() end end; return st.lift() end,
    shape = function() local op = new_op(); if op.tool == "spot" then return end; op.shape = { kind = ({ "Box", "Oval", "Star", "Arrow" })[R(4)], x0 = R(0, W), y0 = R(0, H), x1 = R(0, W), y1 = R(0, H), filled = R(2) == 1, w = op.w }; s.put(op) end,
    fill = function() local c = d.crop or { x = 0, y = 0, w = W, h = H }; s.fill({ tool = "fill", v = R(0, 15) * 17, opacity = 25 * R(4), mirror = 1 }, c.x + R(0, c.w - 1), c.y + R(0, c.h - 1)) end,
    crop = function() local w, h = R(20, W), R(20, H); s.crop(R(5) == 1 and { x = 0, y = 0, w = W, h = H } or { x = R(0, W - w), y = R(0, H - h), w = w, h = h }) end,
    erase = function() local op = #d.ops > 0 and d.ops[R(#d.ops)]; if op then s.erase(op) end end,
    clear = function() if #d.ops > 12 then s.clear() end end,
    zoom = function() s.zoom(s.z == 1 and 2 or 1) end,
}
local names = { "line", "line", "line", "shape", "shape", "fill", "crop", "crop", "erase", "clear", "zoom" }
local states = { key() }                     -- one for each step that can be taken back
local function changed() while #states > #d.steps do table.remove(states) end; states[#d.steps + 1] = key() end
for n = 1, 130 do
    local r = R(10)
    if r <= 2 then for k = 1, R(4) do if s.undo() then if key() ~= states[#d.steps + 1] then wrong("undo") end; did.undo = (did.undo or 0) + 1 end end
    elseif r == 3 then for k = 1, R(3) do if s.redo() and key() ~= states[#d.steps + 1] then wrong("redo") end end
    else
        local name, before, c, steps = names[R(#names)], look(s.flat), d.crop, #d.steps
        acts[name](); did[name] = (did[name] or 0) + 1
        if #d.steps ~= steps then changed() end
        if name ~= "crop" and name ~= "erase" and name ~= "clear" and outside(before, look(s.flat), c) then wrong("drawn outside: " .. name) end
        if name == "crop" and before ~= look(s.flat) then wrong("a crop changes the picture") end
    end
    if anew(d) ~= look(s.flat) then wrong("not the same when drawn again") end
    local p, c = s.picture(false), d.crop or { w = W, h = H }
    if p.w ~= c.w or p.h ~= c.h then wrong("size of the picture") end
    if n %% 6 == 0 then
        d:save(); local text = drive["one.draw"]
        drive["two.draw"] = text; local e = doc.open("two")
        local function crops(x) local c = x.crop; return c and table.concat({ c.x, c.y, c.w, c.h }, " ") or "" end
        if crops(e) ~= crops(d) or anew(e) ~= look(s.flat) then wrong("opened again") end
        e = doc.open("two"); if crops(e) ~= crops(d) or anew(e) ~= look(s.flat) then wrong("opened twice") end
        drive["two.draw"] = d:whole(true); e = doc.open("two"); if crops(e) ~= crops(d) or anew(e) ~= look(s.flat) then wrong("the copy") end
        local copy = drive["two.draw"]; if copy ~= d:whole(true) then wrong("opening a copy changes its file") end
    end
end
-- cut off inside the crop line, at every byte
local first = "inktop-draw 1 536 724 .\n1 m paper dots .\n2 k 10 20 300 400 .\n"
local last = "3 k 100 200 300 400 .\n"
for n = 0, #last do
    drive["cut.draw"] = first .. last:sub(1, n)
    local e = doc.open("cut"); local c = e.crop
    if (c.x == 100) ~= (n >= #last - 1) or c.w ~= 300 then wrong("cut off at " .. n) end
    e:cut({ x = 1, y = 2, w = 3, h = 4 }); e:save(); e = doc.open("cut"); if e.crop.x ~= 1 or e.crop.h ~= 4 or e.about.paper ~= "dots" then wrong("and the next crop, after " .. n) end
end
for _, t in ipairs({ "0 0 0 5", "0 0 537 5", "530 0 10 10", "-1 0 10 10", "1.5 0 10 10", "1 2 3", "x" }) do
    drive["cut.draw"] = first .. "3 k " .. t .. " .\n4 u .\n"; local e = doc.open("cut"); if e.crop then wrong("a crop that cannot be: " .. t) end
end
for what, n in pairs(bad) do io.write(what, ": ", n, "; ") end
io.write("done ", did.crop or 0, " ", did.undo or 0, " ", did.fill or 0, "\n")
"""


def crops():                                    # without the page: crop, draw, Undo, Redo, zoom, Whole line, Clear and opening again in any order
    write(T + "/crops.lua", CROPS % (ROOT + "/apps/draw", ROOT + "/kindle/inktop"))
    jobs = [subprocess.Popen([fk.LUA, T + "/crops.lua", str(n)], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True) for n in range(1, 5)]
    for n, j in enumerate(jobs, 1):
        out, err = j.communicate(timeout=150); ok("run %d, 130 steps (crops, steps taken back, fills: %s) %s" % (n, out.strip(), err[-400:]), re.fullmatch(r"done \d+ \d+ \d+\n", out) is not None)


def crop():                                     # the page
    K = (1347 - 88 - 134 - 96) / HIGH           # how large the sheet is shown there
    X0 = (1072 - round(1072 * K)) / 2; Y0 = TOP + 48
    on = lambda x, y: (X0 + x * K, Y0 + y * K)  # from the sheet to the Crop page
    def drag(a, b): stroke(line(on(*a), on(*b), 12), 0.02); time.sleep(0.25)
    crops_ = lambda path=None: [l.split(" k", 1)[1][:-2].strip() for l in read(path or newest()).splitlines() if re.match(r"\d+ k", l)]
    def near(text, *want): got = [int(v) for v in text.split()]; return len(got) == 4 and all(abs(a - b) <= 3 for a, b in zip(got, want))
    def page(): tap("more"); tap("Crop"); wait(lambda: shows("title Crop")); time.sleep(0.3)
    def done(): tap("Done"); wait(lambda: not shows("title Crop")); time.sleep(0.3)
    photo(US + "/pictures/tall.png", (1072, 1259)); p = open_draw(); stroke(wave(200, 500)); stroke(line((100, 1000), (900, 1000))); plain = sheet(); tap("more"); picture("more"); ks.quick(1066, 1200); time.sleep(0.2)
    page(); picture("crop"); im = ks.look()
    ok("the whole sheet with a free margin around it", near("%d %d 0 0" % on(0, 0), 98, 237, 0, 0) and im.getpixel((20, 700)) == 0xCC and im.getpixel((round(X0) + 40, 700)) == 255)
    ok("at the start the frame is all of it", im.getpixel((round(X0), 600)) == 0 and im.getpixel((round(X0 + 1072 * K), 600)) == 0)
    drag((0, 0), (200, 250)); drag((1072, 1259), (972, 1059)); im = ks.look(); picture("crop-frame"); x, y = on(200, 250)
    ok("outside the frame the grey cover lies on the picture", im.getpixel((round(x) - 30, round(y) + 90)) == im.getpixel((round(x) + 90, round(y) - 30)) == round(255 * 0.38 + 0x77 * 0.62) and im.getpixel((round(x) + 60, round(y) + 60)) == 255)
    ok("the line is black, 3 wide, with a white rim", [im.getpixel((round(x) + dx, round(y) + 130)) for dx in range(-3, 5)] in ([255, 255, 0, 0, 0, 255, 255, 255], [255, 0, 0, 0, 255, 255, 255, 255], [im.getpixel((round(x) - 30, round(y) + 90)), 255, 255, 0, 0, 0, 255, 255]))
    n = len(read(T + "/trace.drawn").splitlines()); drag((972, 700), (900, 700)); rects = [tuple(map(int, l.split())) for l in read(T + "/trace.drawn").splitlines()[n:]]
    ok("dragging an edge draws only small parts: %s" % rects, rects and max(r[2] * r[3] for r in rects) < 60000 and sum(r[2] * r[3] for r in rects) < 250000); drag((900, 700), (972, 700))
    tap("Done"); wait(lambda: not shows("title Crop")); time.sleep(0.5); picture("cropped"); now = sheet()
    ok("the file has the crop: %s" % crops_(), wait(lambda: len(crops_()) == 1, 4) and near(crops_()[0], 200, 250, 772, 809)); cx, cy, cw, ch = map(int, crops_()[0].split())
    inside = (cx, cy, cx + cw, cy + ch)
    ok("inside, nothing has moved or grown; outside is plain grey", not differ(now.crop(inside), plain.crop(inside)) and all(now.crop(b).getextrema() == (0xCC, 0xCC) for b in ((0, 0, 1072, cy), (0, cy + ch, 1072, HIGH), (0, 0, cx, HIGH), (cx + cw, 0, 1072, HIGH))))
    stroke(line((cx - 150, TOP + 500), (cx - 50, TOP + 500))); ok("outside takes no strokes", not differ(now, sheet()) and saved(2))
    option("marker", "style Solid", "Opacity 100 %"); grey(0); stroke(line((cx + 60, TOP + cy + 5), (cx + 400, TOP + cy + 5))); over = sheet(); ok("a wide one at the edge ends there", saved(3) and over.crop((0, 0, 1072, cy)).getextrema() == (0xCC, 0xCC) and over.getpixel((cx + 200, cy)) < 30 and "clip=%d,%d,%d,%d" % inside in ops()[2]["text"])
    tap("more"); tap("Mirror 2"); ks.quick(1066, 1200); time.sleep(0.2); stroke(line((cx + 20, TOP + 700), (cx + 60, TOP + 700))); im = sheet()
    ok("Mirror keeps the middle of the whole sheet", im.getpixel((1072 - cx - 60, 700)) < 30 and im.getpixel((cx + 40, 700)) < 30); tap("undo"); tap("undo"); tap("more"); tap("Mirror Off"); ks.quick(1066, 1200); time.sleep(0.2)
    option("fill", "Opacity 100 %"); grey(8); pour(cx + 300, TOP + cy + 300); im = sheet(); ok("Fill stops at the crop", saved(3) and im.getpixel((cx + 1, cy + 1)) == 136 and im.crop((0, 0, cx, HIGH)).getextrema() == (0xCC, 0xCC)); picture("cropped-fill")
    tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); time.sleep(0.3); png = Image.open(max(glob.glob(PICTURES + "/*"), key=os.path.getmtime)).convert("L")
    ok("the saved picture has only the part inside", png.size == (cw, ch) and not differ(png.crop((0, 0, cw, ch - 200)), im.crop((cx, cy, cx + cw, cy + ch - 200))))
    tap("more"); tap("Open"); wait(lambda: not shows(" waits"), 8); small = Image.open(files()[0][:-5] + ".small"); ok("so has the small picture", abs(small.width / small.height - cw / ch) < 0.01); picture("open-cropped"); tap("Back")
    first = newest(); tap("more"); tap("Copy"); wait(lambda: len(files()) == 2); time.sleep(0.8); second = next(f for f in files() if f != first)
    ok("Copy takes it along", crops_(second) == crops_(first)[:1] and not differ(im.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100)))); text = read(second)
    ok("it ends", stop(p)); p = open_draw(); ok("opened again: the same", not differ(im.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))) and read(second).startswith(text))
    page(); drag((500, 650), (400, 650)); tap("Done"); time.sleep(0.5); moved = sheet(); ok("the inside moves the frame", wait(lambda: len(crops_()) == 2, 4) and near(crops_()[1], cx - 100, cy, cw, ch)); ok("and shows what was hidden", moved.getpixel((cx - 50, 1000 - TOP)) < 60)
    tap("undo"); ok("Undo knows the crop", not differ(im.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100)))); tap("redo"); ok("Redo too", not differ(moved.crop((0, 0, 1072, 1100)), sheet().crop((0, 0, 1072, 1100))))
    page(); tap("Whole picture"); im = ks.look(); ok("Whole picture resets the frame", im.getpixel((round(X0), 600)) == 0 and im.getpixel((round(X0) + 40, 700)) not in (0xCC, 168)); tap("Done"); time.sleep(0.5); wide = sheet(); picture("wide-again"); ok("no stroke was lost: the line goes on to its end", all(wide.getpixel((x, 1000 - TOP)) < 60 for x in (110, cx - 60, cx + cw + 30 if cx + cw + 30 < 895 else 890))); ok("without a crop: %s" % crops_(), wait(lambda: crops_()[-1] == "", 4))
    tap("more"); tap("Clear"); page(); tap("Shape Square"); im = ks.look(); picture("crop-square"); done(); wait(lambda: crops_()[-1] != "", 4); got = [int(v) for v in crops_()[-1].split()]; ok("Square: %s" % got, got[2] == got[3] == 1072 and got[0] == 0)
    page(); tap("Shape Screen"); tap("Cancel"); time.sleep(0.4); n = len(crops_()); ok("Cancel changes nothing", [int(v) for v in crops_()[-1].split()] == got)
    page(); tap("Whole picture"); tap("Shape Screen"); done(); wait(lambda: len(crops_()) > n, 4); got = [int(v) for v in crops_()[-1].split()]; ok("Screen: %s" % got, abs(got[2] / got[3] - 1072 / 1448) < 0.002 and got[3] == HIGH)
    page(); tap("Done"); time.sleep(0.4); ok("Done without a change writes nothing", len(crops_()) == n + 1)
    stroke(wave(300, 800)); tap("more"); tap("Clear"); ok("Clear keeps the crop", sheet().getpixel((got[0] - 20, 500)) == 0xCC and sheet().getpixel((got[0] + 20, 500)) == 255); tap("undo")
    page(); day = ks.look().crop((0, TOP, 1072, 1448)); tap("Cancel"); tap("zoom"); tap("Zoom in"); tap("Zoom in"); time.sleep(1); tap("Move"); [(stroke(line((200, 800), (900, 800), 10), 0.02), time.sleep(0.5)) for _ in range(3)]; time.sleep(1); im = sheet(); picture("cropped-400"); e = next(x for x in range(1072) if im.getpixel((x, 500)) != 0xCC); ok("zoomed in, the crop ends at the same place: %d, %s" % (e, got), abs(e - got[0] * 4) < 3)
    page(); ok("and the page Crop shows the whole sheet then too", not differ(day, ks.look().crop((0, TOP, 1072, 1448)))); tap("Cancel")
    tap("zoom 400 %"); time.sleep(0.6); tap("zoom"); [(tap("undo"), time.sleep(0.1)) for _ in range(12)]; tap("more"); tap("Trace a photo"); wait(lambda: shows("photo " + US + "/pictures/tall.png true"), 10); tap("photo " + US + "/pictures/tall.png true"); wait(lambda: shows("free\tsheet") and sheet().getpixel((536, 300)) < 200, 8); page(); tap("Whole picture"); done(); im = sheet(); time.sleep(1.4)
    n = len(crops_()); page(); drag((0, 600), (300, 600)); picture("crop-trace"); done(); now = sheet(); wait(lambda: len(crops_()) > n, 4); c = [int(v) for v in crops_()[-1].split()]; box = (c[0], 0, 1072, 1100)
    ok("the traced photo stays with the whole sheet: %s" % c, 150 < c[0] and not differ(im.crop(box), now.crop(box)) and now.crop((0, 0, c[0], HIGH)).getextrema() == (0xCC, 0xCC))
    m = memory()["VmRSS"]; page(); n = memory()["VmRSS"]; tap("Cancel"); ok("memory: %d MB, %d MB on the page Crop" % (m / 1024, n / 1024), n < 160 * 1024)
    # dark mode: the picture, the frame and the handles look the same
    page(); day = ks.look(); night(True); time.sleep(0.6); dark_ = ks.look(); picture("crop-dark"); b = tuple(round(v) for v in (*on(0, 0), *on(1072, HIGH))); ok("dark mode: the picture and the frame look as in light", not differ(day.crop(b), dark_.crop(b))); night(False); time.sleep(0.4); tap("Cancel")
    ok("it ends", stop(p)); ok("nothing went wrong", "stack traceback" not in read(LOG))


def cropold():                                  # Crop on a drawing from before, which is higher than the page; and on a full drive
    K = (1347 - 88 - 134 - 96) / 1448; X0 = (1072 - round(1072 * K)) / 2; Y0 = TOP + 48
    on = lambda x, y: (X0 + x * K, Y0 + y * K)
    def drag(a, b): stroke(line(on(*a), on(*b), 12), 0.02); time.sleep(0.25)
    def page(): tap("more"); tap("Crop"); wait(lambda: shows("title Crop")); time.sleep(0.3)
    def done(): tap("Done"); wait(lambda: not shows("title Crop")); time.sleep(0.3)
    crops_ = lambda: [l.split(" k", 1)[1][:-2].strip() for l in read(path).splitlines() if re.match(r"\d+ k", l)]
    path = DRAWINGS + "/2026-12-28 10.00.00.draw"
    write(path, journal([("pen", "Fineliner", 0, 8, 100, 2, 0, line((100, 30), (900, 30))), ("pen", "Brush", 0, 20, 100, 2, 0, wave(200, 600, 600)), ("pen", "Fineliner", 0, 300, 100, 2, 0, line((100, 1300), (900, 1300), 400))]))
    p = open_draw(); plain = sheet(); page(); im = ks.look(); picture("crop-old")
    ok("Crop shows all of an old drawing, its hidden top too", im.getpixel(tuple(round(v) for v in on(500, 30))) < 120 and abs((1072 - 2 * X0) / (1448 * K) - 1072 / 1448) < 0.002)
    drag((0, 1448), (0, 1000)); done(); ok("its lower part away", wait(lambda: len(crops_()) == 1, 4)); c = [int(v) for v in crops_()[0].split()]; im = sheet()
    ok("nothing has moved: %s" % c, c[:3] == [0, 0, 1072] and abs(c[3] - 1000) < 4 and not differ(im.crop((0, 0, 1072, c[3] - TOP)), plain.crop((0, 0, 1072, c[3] - TOP))) and im.crop((0, c[3] - TOP, 1072, HIGH)).getextrema() == (0xCC, 0xCC))
    tap("more"); tap("Save"); wait(lambda: shows("message Saved"), 10); time.sleep(0.3); f = Image.open(glob.glob(PICTURES + "/*")[0]).convert("L"); ok("the picture has the hidden top and ends at the crop", f.size == (1072, c[3]) and f.getpixel((500, 30)) < 20)
    ok("the strokes are all in the file", len(ops(path)) == 3); ok("it ends", stop(p)); p = open_draw(); ok("opened again: the same", not differ(im, sheet())); size = os.path.getsize(path)
    # no room for the line of the crop
    os.sync(); subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=%d:unlimited" % (size + 5)], check=True)
    page(); tap("Whole picture"); drag((0, 0), (300, 0)); done(); ok("a full drive: it says that it is not saved", wait(lambda: shows("message Not saved: the drive is full."), 4)); now = sheet()
    ok("the file is not torn, and the page shows the crop", os.path.getsize(path) == size and now.crop((0, 300, 290, 900)).getextrema() == (0xCC, 0xCC))
    subprocess.run(["prlimit", "--pid", str(pid()), "--fsize=unlimited:unlimited"], check=True); stroke(line((600, 900), (700, 900))); ok("with room again it is written", wait(lambda: len(crops_()) == 2 and not shows("message Not"), 5) and len(ops(path)) == 4)
    now = sheet(); stop(p, signal.SIGKILL); p = open_draw(); ok("and it is there after a crash", not differ(now, sheet()))
    # a crop in the file that cannot be
    stop(p); good = read(path)
    for what, bad in (("outside the sheet", "k 0 0 5000 10"), ("empty", "k 5 5 0 0"), ("without its end", "k 1 2")):
        write(path, good + "%d %s .\n" % (900, bad)); p = open_draw(); ok("a crop that is %s is left out" % what, not differ(now, sheet())); stop(p)
    ok("nothing went wrong", "stack traceback" not in read(LOG))


def many():                                     # 500 strokes: how much memory, how long
    p = open_draw(); empty = memory()["VmRSS"]; ok("it ends", stop(p))
    styles = [(t, s) for t in TOOLS for s in TOOLS[t]]
    list_ = [(t, s, 34 * (n % 7), 8 if t == "pen" else 36, 100 if t != "shade" else 50, 2, 20, wave(40 + n * 37 % 760, 260 + n * 53 % 1120, 240, 30, 100)) for n, (t, s) in ((n, styles[n % len(styles)]) for n in range(500))]
    write(DRAWINGS + "/2026-12-28 10.00.00.draw", journal(list_)); os.remove(DRAWINGS + "/draw.conf") if os.path.exists(DRAWINGS + "/draw.conf") else None
    start = time.time(); p = open_draw(); opened = time.time() - start; full = memory()
    def timed(fn, test):
        start = time.time(); fn(); wait(test, 20); return time.time() - start
    count = lambda: read(LOG).count("full refresh")
    tap("eraser"); option("eraser", "Erase Whole line")
    before = sheet(); start = time.time(); ks.quick(400, 800); wait(lambda: differ(before, ks.look().crop((0, TOP, 1072, 1448))), 10); line_ = time.time() - start
    now = sheet(); start = time.time(); tap("undo"); wait(lambda: not differ(before, ks.look().crop((0, TOP, 1072, 1448))), 10); back = time.time() - start - 0.12
    tap("zoom"); start = time.time(); tap("Zoom in"); wait(lambda: count() == 1, 30); sharp = time.time() - start - 0.4
    tap("pen"); stroke(wave(300, 800)); ok("drawing goes on in it", saved(501)); after = memory()
    ok("500 strokes: the file has %d KB; memory %d MB when empty, %d MB with them, %d MB zoomed in" % (os.path.getsize(newest()) / 1024, empty / 1024, full["VmRSS"] / 1024, after["VmRSS"] / 1024), after["VmRSS"] < 160 * 1024)
    ok("times on this computer: open %.1f s (0.5 of it this test's), Whole line %.2f s, its Undo %.2f s, sharp at 200 %% %.2f s" % (opened, line_, back, sharp), opened < 8 and line_ < 3 and sharp < 8)
    # how much of the glass one stroke draws
    n = len(read(T + "/trace.drawn").splitlines()); points = line((200, 500), (800, 520), 60); stroke(points, 0.012); time.sleep(0.4)
    rects = [tuple(map(int, l.split())) for l in read(T + "/trace.drawn").splitlines()[n:]]
    ok("a line of 600 px is drawn in %d small parts, the largest %d px wide; nothing larger" % (len(rects), max(r[2] for r in rects)), max(r[2] * r[3] for r in rects) < 60000 and sum(r[2] * r[3] for r in rects) < 60000)
    ok("it ends", stop(p))


def garden():                                   # one drawing with every tool, by finger; the picture is for people to look at
    p = open_draw()
    def shape(name, a, b, v, inside, *more): grey(v); option("shapes", "style " + name, inside, *more); stroke(line(a, b))
    shape("Oval", (760, 260), (920, 420), 9, "Inside Filled", "With Pen", "Sides Even")
    for n in range(8): stroke_at = [(840 + r * math.cos(n * math.pi / 4), 340 + r * math.sin(n * math.pi / 4)) for r in (105, 150)]; option("shapes", "style Line"); stroke(line(*stroke_at))
    shape("Box", (300, 760), (640, 1060), 2, "Inside Empty", "Sides Free"); shape("Triangle", (260, 560), (680, 760), 2, "Inside Empty"); shape("Round box", (350, 830), (440, 920), 2, "Inside Empty"); shape("Star", (480, 640), (550, 700), 2, "Inside Filled"); shape("Arrow", (120, 700), (120, 420), 4, "Inside Empty")
    tap("fill"); grey(10); pour(620, 1000); grey(4); pour(470, 620); grey(13); pour(395, 875); time.sleep(0.4)
    option("pen", "style Calligraphy"); grey(0); stroke(line((520, 1055), (520, 880)) + line((520, 880), (600, 880)) + line((600, 880), (600, 1055)))
    option("marker", "style Flat"); grey(10); stroke(line((60, 1100), (1010, 1100), 40)); option("marker", "style Dry"); grey(8); stroke(wave(60, 1150, 950, 10))
    option("marker", "style Round"); grey(12); stroke(line((560, 1240), (1010, 1240))); option("marker", "style Solid"); grey(11); stroke(line((60, 1240), (460, 1240)))
    for n, s in enumerate(TOOLS["shade"]): option("shade", "style " + s); grey(3 + n % 3); stroke(wave(60 + n % 4 * 250, 1310 + n // 4 * 70, 190, 10))
    option("pen", "style Fineliner"); grey(1); stroke(line((860, 1060), (860, 760)))
    option("pen", "style Brush"); grey(2); stroke([(860 + 90 * math.sin(i / 40 * 2 * math.pi) * abs(math.cos(i / 40 * math.pi * 1.0)), 760 - 60 * math.cos(i / 40 * 2 * math.pi)) for i in range(41)])
    option("pen", "style Pencil"); grey(4); stroke([(860 + 80 * i / 20, 960 - 60 * math.sin(i / 20 * math.pi)) for i in range(21)]); option("pen", "style Dashes"); stroke(wave(120, 330, 480, 30))
    tap("eraser"); stroke(line((340, 990), (460, 990))); im = sheet(); picture("every-tool")
    ok("strokes without a pause are saved meanwhile", files() and len(ops()) > 30); time.sleep(1.5)
    used = {(o["tool"], o["style"]) for o in ops() if "style" in o}; tools_used = {o["tool"] for o in ops() if "tool" in o}
    ok("one drawing with every tool: %s" % sorted(tools_used), {"pen", "marker", "shade", "fill", "spot"} <= tools_used and {s.replace(" ", "_") for t in ("pen", "marker", "shade") for s in TOOLS[t]} <= {s for _, s in used})
    ok("it ends", stop(p)); p = open_draw(); ok("and it opens again as it was", not differ(im, sheet())); ok("it ends again", stop(p))


run_parts({"garden": garden, "look": look, "tools": tools, "undo": undo, "over": over, "covers": covers, "shapes": shapes, "recents": recents, "zoom": zoom, "more": more, "trouble": trouble, "leaving": leaving, "canvas": canvas, "size": size, "crop": crop, "crops": crops, "cropold": cropold, "many": many}, 5)
