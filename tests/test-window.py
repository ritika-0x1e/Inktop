#!/usr/bin/env python3
"""Runs the first-window test on a computer, in a nested screen, with real taps. It does not test a real Kindle.

Needs Xephyr, GTK 2, Pillow and a LuaJIT:  INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-window.py [folder for pictures]
"""
import ctypes as c, os, shutil, subprocess, sys, tempfile, time
from PIL import Image

LUA = os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT to a luajit program")
UI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../kindle/inktop/ui")
T = tempfile.mkdtemp()
PICTURES = sys.argv[1] if len(sys.argv) > 1 else T
SCREEN = ":%d" % (70 + os.getpid() % 900)
BAR = 101                                       # height of the Kindle's status bar, as seen on the Kindle
X, XT = c.CDLL("libX11.so.6"), c.CDLL("libXtst.so.6")


class XImage(c.Structure):
    _fields_ = [("w", c.c_int), ("h", c.c_int), ("xo", c.c_int), ("f", c.c_int), ("data", c.c_void_p)] + \
               [(n, c.c_int) for n in ("bo", "unit", "bit", "pad", "depth", "bpl", "bpp")]


X.XOpenDisplay.restype = c.c_void_p
X.XDefaultRootWindow.argtypes, X.XDefaultRootWindow.restype = [c.c_void_p], c.c_ulong
X.XGetImage.restype = c.POINTER(XImage)
X.XGetImage.argtypes = [c.c_void_p, c.c_ulong, c.c_int, c.c_int, c.c_uint, c.c_uint, c.c_ulong, c.c_int]
X.XSync.argtypes = [c.c_void_p, c.c_int]
X.XQueryTree.argtypes = [c.c_void_p, c.c_ulong] + [c.c_void_p] * 4
X.XGetGeometry.argtypes = [c.c_void_p, c.c_ulong] + [c.c_void_p] * 7
X.XMoveResizeWindow.argtypes = [c.c_void_p, c.c_ulong, c.c_int, c.c_int, c.c_uint, c.c_uint]
XT.XTestFakeMotionEvent.argtypes = [c.c_void_p, c.c_int, c.c_int, c.c_int, c.c_ulong]
XT.XTestFakeButtonEvent.argtypes = [c.c_void_p, c.c_uint, c.c_int, c.c_ulong]


def look(name=None):
    i = X.XGetImage(d, root, 0, 0, 1072, 1448, 0xffffffff, 2).contents
    im = Image.frombuffer("RGB", (1072, 1448), c.string_at(i.data, i.bpl * i.h), "raw", "BGRX", i.bpl, 1).convert("L")
    if name:
        im.save(os.path.join(PICTURES, name + ".png"))
    return im


def finger(x, y, down):
    XT.XTestFakeMotionEvent(d, -1, x, y, 0)
    XT.XTestFakeButtonEvent(d, 1, down, 0)
    X.XSync(d, 0)
    time.sleep(0.06)


def tap(x, y):
    finger(x, y, 1)
    finger(x, y, 0)


def shrink():
    """What the Kindle's window manager does to a page after it opens."""
    r, p, kids, n = c.c_ulong(), c.c_ulong(), c.POINTER(c.c_ulong)(), c.c_uint()
    X.XQueryTree(d, root, c.byref(r), c.byref(p), c.byref(kids), c.byref(n))
    for k in kids[:n.value]:
        v = [c.c_ulong(), c.c_int(), c.c_int(), c.c_uint(), c.c_uint(), c.c_uint(), c.c_uint()]
        X.XGetGeometry(d, k, *[c.byref(a) for a in v])
        if v[3].value == 1072:
            X.XMoveResizeWindow(d, k, 0, BAR, 1072, 1448 - BAR)
    X.XSync(d, 0)


def start(kind):
    global log
    log = os.path.join(T, "log")
    open(log, "w").close()
    p = subprocess.Popen([LUA, T + "/ui/window-test.lua", kind, open("/proc/uptime").read().split()[0], log], env=env)
    end = time.time() + 5
    while " shown " not in open(log).read() and time.time() < end and p.poll() is None:
        time.sleep(0.05)
    time.sleep(0.2)
    return p


def ended(p):
    try:
        return p.wait(3)
    except subprocess.TimeoutExpired:
        p.kill()
        return "still open"


failed = []


def ok(what, good):
    print(("ok   " if good else "FAIL ") + what)
    if not good:
        failed.append(what)
        print("     " + open(log).read().replace("\n", "\n     "))


shutil.copytree(UI, T + "/ui")
os.mkdir(T + "/bin")
with open(T + "/bin/lipc-get-prop", "w") as f:
    f.write("#!/bin/sh\ncat %s/mode\n" % T)
os.chmod(T + "/bin/lipc-get-prop", 0o755)
mode = lambda m: open(T + "/mode", "w").write(m + "\n")
mode("Y8")
env = dict(os.environ, DISPLAY=SCREEN, PATH=T + "/bin:" + os.environ["PATH"])
server = subprocess.Popen(["Xephyr", SCREEN, "-screen", "1072x1448", "-ac", "-br", "-noreset"], stderr=subprocess.DEVNULL)
try:
    d = None
    for _ in range(50):
        d = X.XOpenDisplay(SCREEN.encode())
        if d:
            break
        time.sleep(0.1)
    root = X.XDefaultRootWindow(d)
    CLOSE = (200, 1448 - 60)                    # where the button has to be on the glass

    p = start("page")
    shrink()
    time.sleep(0.4)
    im = look("page")
    ok("the whole Close button is on the screen after the page is shortened",
       im.crop((56, 1300, 360, 1448)).getbbox() is not None and im.getpixel((200, 1448 - 104 + 1)) < 80 and im.getpixel((200, 1448 - 18)) < 80)
    tap(800, 900)
    ok("a tap on empty space does nothing", p.poll() is None and "on nothing" in open(log).read())
    finger(*CLOSE, 1)
    ok("the button inverts while it is held", look("pressed").getpixel((80, CLOSE[1])) < 40)
    finger(700, 500, 0)
    ok("sliding off closes nothing, and the button turns back", p.poll() is None and look().getpixel((80, CLOSE[1])) > 200)
    before = look()
    mode("Y8INV")
    open(T + "/ui/dark-events", "w").write("x\n")
    time.sleep(1)
    after = look("dark-as-drawn")
    after.point(lambda v: 255 - v).save(os.path.join(PICTURES, "dark-as-seen.png"))
    changed = [y for y in range(1448) if before.crop((56, y, 496, y + 1)).tobytes() != after.crop((56, y, 496, y + 1)).tobytes()]
    ok("switching dark mode changes only the corrected picture", changed and 250 < changed[-1] - changed[0] < 300)
    tap(*CLOSE)
    ok("one tap on Close closes it", ended(p) == 0)

    p = start("page")
    p.kill()
    ended(p)
    time.sleep(0.2)
    ok("nothing is left on the screen after a kill", look().getbbox() is None)

    p = start("popup")
    look("popup")
    tap(200, 380)
    ok("the popup closes by its button", ended(p) == 0)
finally:
    server.terminate()
    shutil.rmtree(T)
sys.exit(1 if failed else 0)
