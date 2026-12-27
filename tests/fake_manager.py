#!/usr/bin/env python3
"""A window manager for the nested screen that answers late, as the Kindle's does after a reader. Usage: fake_manager.py <file with the seconds> <height of the bar>

What the home asks for is done in the order in which it was asked, each that many seconds later. All other windows are shown at once.
"""
import ctypes as c, select, sys, time

X = c.CDLL("libX11.so.6")
W, P = c.c_ulong, c.c_void_p
X.XOpenDisplay.restype, X.XDefaultRootWindow.restype = P, W
X.XDefaultRootWindow.argtypes, X.XSelectInput.argtypes, X.XNextEvent.argtypes = [P], [P, W, c.c_long], [P, P]
X.XFetchName.argtypes, X.XSync.argtypes, X.XPending.argtypes, X.XConnectionNumber.argtypes = [P, W, c.POINTER(c.c_char_p)], [P, c.c_int], [P], [P]
X.XMapRaised.argtypes = X.XUnmapWindow.argtypes = [P, W]
X.XMoveResizeWindow.argtypes, X.XConfigureWindow.argtypes = [P, W, c.c_int, c.c_int, c.c_uint, c.c_uint], [P, W, c.c_uint, P]
quiet = c.CFUNCTYPE(c.c_int, P, P)(lambda d, e: 0)
X.XSetErrorHandler(quiet)
d = X.XOpenDisplay(None)
root = X.XDefaultRootWindow(d)
X.XSelectInput(d, root, 1 << 20 | 1 << 19)       # to be asked before a window is shown, and to hear of what happens to them
X.XSync(d, 0)
BAR = int(sys.argv[2])
event, waiting = c.create_string_buffer(192), []
number = lambda at, kind=c.c_int: kind.from_buffer(event, at).value


def is_home(w):
    name = c.c_char_p()
    return bool(X.XFetchName(d, w, c.byref(name))) and b"org.inktop.home" in (name.value or b"")


def show(w):
    X.XMoveResizeWindow(d, w, 0, BAR, 1072, 1448 - BAR)
    X.XMapRaised(d, w)


print("ready", flush=True)
while True:
    while X.XPending(d):
        X.XNextEvent(d, event)
        kind, w = number(0), number(40, W)
        due = time.time() + float(open(sys.argv[1]).read() or 0)
        if kind == 20:                          # please show it
            if is_home(w): waiting.append((due, show, (w,)))
            else: X.XMapRaised(d, w)
        elif kind == 18 and number(16) and is_home(w): waiting.append((due, X.XUnmapWindow, (d, w)))         # it takes itself away, and says so
        elif kind == 23 and not is_home(w):     # another place or size: as asked
            changes = (c.c_int * 10)(*[number(at) for at in (48, 52, 56, 60, 64)])
            X.XConfigureWindow(d, w, number(88, W) & 31, changes)
    while waiting and waiting[0][0] <= time.time():
        _, do, words = waiting.pop(0)
        do(*words)
    X.XSync(d, 0)
    if not X.XPending(d): select.select([X.XConnectionNumber(d)], [], [], 0.02)
