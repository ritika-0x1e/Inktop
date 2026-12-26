"""A nested screen the size of a Kindle's, with real taps. Shared by the window tests. Needs Xephyr and Pillow."""
import ctypes as c, os, subprocess, time
from PIL import Image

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


def look(path=None):
    i = X.XGetImage(d, root, 0, 0, 1072, 1448, 0xffffffff, 2).contents
    im = Image.frombuffer("RGB", (1072, 1448), c.string_at(i.data, i.bpl * i.h), "raw", "BGRX", i.bpl, 1).convert("L")
    if path:
        im.save(path)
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


def open_screen():
    global d, root
    server = subprocess.Popen(["Xephyr", SCREEN, "-screen", "1072x1448", "-ac", "-br", "-noreset"], stderr=subprocess.DEVNULL)
    d = None
    for _ in range(50):
        d = X.XOpenDisplay(SCREEN.encode())
        if d:
            break
        time.sleep(0.1)
    root = X.XDefaultRootWindow(d)
    return server
