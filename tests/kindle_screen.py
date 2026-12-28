"""A nested screen the size of a Kindle's, with real taps. Shared by the window tests. Needs Xephyr and Pillow."""
import ctypes as c, os, select, signal, subprocess, sys, threading, time
from PIL import Image

SCREEN = None                                   # set by open_screen
BAR = 101                                       # height of the Kindle's status bar, as seen on the Kindle
X, XT = c.CDLL("libX11.so.6"), c.CDLL("libXtst.so.6")


class XImage(c.Structure):
    _fields_ = [("w", c.c_int), ("h", c.c_int), ("xo", c.c_int), ("f", c.c_int), ("data", c.c_void_p)] + \
               [(n, c.c_int) for n in ("bo", "unit", "bit", "pad", "depth", "bpl", "bpp")]


X.XOpenDisplay.restype = c.c_void_p
X.XDefaultRootWindow.argtypes, X.XDefaultRootWindow.restype = [c.c_void_p], c.c_ulong
X.XCreateSimpleWindow.restype = c.c_ulong
X.XCreateSimpleWindow.argtypes = [c.c_void_p, c.c_ulong, c.c_int, c.c_int, c.c_uint, c.c_uint, c.c_uint, c.c_ulong, c.c_ulong]
X.XGetImage.restype = c.POINTER(XImage)
X.XGetImage.argtypes = [c.c_void_p, c.c_ulong, c.c_int, c.c_int, c.c_uint, c.c_uint, c.c_ulong, c.c_int]
X.XSync.argtypes = [c.c_void_p, c.c_int]
X.XQueryTree.argtypes = [c.c_void_p, c.c_ulong] + [c.c_void_p] * 4
X.XMoveResizeWindow.argtypes = [c.c_void_p, c.c_ulong, c.c_int, c.c_int, c.c_uint, c.c_uint]
XT.XTestFakeMotionEvent.argtypes = [c.c_void_p, c.c_int, c.c_int, c.c_int, c.c_ulong]
XT.XTestFakeButtonEvent.argtypes = [c.c_void_p, c.c_uint, c.c_int, c.c_ulong]


turned = lambda: False                           # is dark mode on? fake_kindle.py asks the pretended Kindle


def look(path=None, memory=False):
    """What the eye sees. In dark mode the display turns round everything that is in the screen memory. memory: that memory itself."""
    i = X.XGetImage(d, root, 0, 0, 1072, 1448, 0xffffffff, 2).contents
    im = Image.frombuffer("RGB", (1072, 1448), c.string_at(i.data, i.bpl * i.h), "raw", "BGRX", i.bpl, 1).convert("L")
    if turned() and not memory:
        im = im.point(lambda v: 255 - v)
    if path:
        im.save(path)
    return im


def finger(x, y, down):
    XT.XTestFakeMotionEvent(d, -1, x, y, 0)
    XT.XTestFakeButtonEvent(d, 1, down, 0)
    X.XSync(d, 0)
    time.sleep(0.06)


def button(n, down):                             # another button than the finger's
    XT.XTestFakeButtonEvent(d, n, down, 0)
    X.XSync(d, 0)


def hold(x, y, seconds=0.9):                     # a finger that stays, as the Kindle tells it: after 0.5 s also button 9, down and up. The finger stays down
    finger(x, y, 1)
    time.sleep(max(0, min(seconds, 0.5) - 0.06))
    if seconds > 0.5:
        button(9, 1); button(9, 0)
        time.sleep(seconds - 0.5)


def quick(x, y):                                 # as the Kindle tells a quick tap: down and up within a moment
    XT.XTestFakeMotionEvent(d, -1, x, y, 0)
    XT.XTestFakeButtonEvent(d, 1, 1, 0)
    XT.XTestFakeButtonEvent(d, 1, 0, 0)
    X.XSync(d, 0)


def move(x, y):                                  # the finger that is down moves
    XT.XTestFakeMotionEvent(d, -1, x, y, 0)
    X.XSync(d, 0)
    time.sleep(0.04)


def tap(x, y):
    finger(x, y, 1)
    finger(x, y, 0)


class Attributes(c.Structure):                   # XWindowAttributes
    _fields_ = [(n, c.c_int) for n in ("x", "y", "w", "h", "border", "depth")] + [("visual", c.c_void_p), ("root", c.c_ulong)] + \
               [(n, c.c_int) for n in ("kind", "bits", "wins", "store")] + [("planes", c.c_ulong), ("pixel", c.c_ulong), ("under", c.c_int)] + \
               [("colours", c.c_ulong), ("installed", c.c_int), ("mapped", c.c_int), ("all", c.c_long), ("your", c.c_long), ("no", c.c_long)] + \
               [("redirect", c.c_int), ("screen", c.c_void_p)]


X.XGetWindowAttributes.argtypes = [c.c_void_p, c.c_ulong, c.POINTER(Attributes)]
X.XSetErrorHandler.argtypes = [c.c_void_p]
_quiet = c.CFUNCTYPE(c.c_int, c.c_void_p, c.c_void_p)(lambda d, e: 0)          # a window may go between two questions about it


def shrink(seconds=5):
    """What the Kindle's window manager does to a page after it opens. Waits for a page that has just opened."""
    end = time.time() + seconds
    while not _shrink() and time.time() < end:
        time.sleep(0.05)


def _shrink():
    X.XSetErrorHandler(_quiet)
    found = 0
    r, p, kids, n = c.c_ulong(), c.c_ulong(), c.POINTER(c.c_ulong)(), c.c_uint()
    X.XQueryTree(d, root, c.byref(r), c.byref(p), c.byref(kids), c.byref(n))
    for k in kids[:n.value]:
        a = Attributes()
        if X.XGetWindowAttributes(d, k, c.byref(a)) and a.mapped == 2 and a.w == 1072 and (a.y, a.h) != (BAR, 1448 - BAR):
            X.XMoveResizeWindow(d, k, 0, BAR, 1072, 1448 - BAR)
            found += 1
    X.XSync(d, 0)
    return found


def open_screen():
    """Starts the nested screen, on a number that the X server picks itself: two tests can never get the same one."""
    global d, root, SCREEN
    signal.alarm(90)                            # whatever hangs here, also inside the X library, ends the test instead of waiting for ever
    # Inside a window that is never shown: nothing pops up on the desktop, and nobody can close it by accident.
    desktop = X.XOpenDisplay(None) or sys.exit("There is no screen to work in (DISPLAY)")
    hidden = X.XCreateSimpleWindow(desktop, X.XDefaultRootWindow(desktop), 0, 0, 1072, 1448, 0, 0, 0)
    X.XSync(desktop, 0)
    for _ in range(3):
        r, w = os.pipe()
        server = subprocess.Popen(["Xephyr", "-displayfd", str(w), "-parent", str(hidden), "-screen", "1072x1448", "-ac", "-br", "-noreset"],
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, pass_fds=[w])
        os.close(w)
        with os.fdopen(r) as f:                 # it writes its number when it is ready
            number = f.readline().strip() if select.select([f], [], [], 20)[0] else ""
        late = threading.Timer(8, server.kill)  # a server that does not answer: without it, XOpenDisplay returns
        late.start()
        d = number and X.XOpenDisplay((":" + number).encode())
        late.cancel()
        if d:
            SCREEN, root = ":" + number, X.XDefaultRootWindow(d)
            signal.alarm(0)
            return server
        print("The nested screen did not %s; trying again" % ("answer" if number else "start"), flush=True)
        server.kill()
        server.wait()
    sys.exit("There is no nested screen")
