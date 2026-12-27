#!/usr/bin/env python3
"""Runs the first-window test on a computer, in a nested screen, with real taps. It does not test a real Kindle.

Needs Xephyr, GTK 2, Pillow and a LuaJIT:  INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-window.py [folder for pictures]
"""
import os, shutil, subprocess, sys, tempfile, time
import kindle_screen
from kindle_screen import finger, shrink, tap

LUA = os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT to a luajit program")
UI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../kindle/inktop/ui")
T = tempfile.mkdtemp()
PICTURES = sys.argv[1] if len(sys.argv) > 1 else T
def look(name=None):
    return kindle_screen.look(name and os.path.join(PICTURES, name + ".png"))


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


shutil.copytree(UI, T + "/ui"); shutil.copy(os.path.join(os.path.dirname(os.path.abspath(__file__)), "kindle/window-test.lua"), T + "/ui")
os.mkdir(T + "/bin")
with open(T + "/bin/lipc-get-prop", "w") as f:
    f.write("#!/bin/sh\ncat %s/mode\n" % T)
os.chmod(T + "/bin/lipc-get-prop", 0o755)
mode = lambda m: open(T + "/mode", "w").write(m + "\n")
mode("Y8")
server = kindle_screen.open_screen()
env = dict(os.environ, DISPLAY=kindle_screen.SCREEN, PATH=T + "/bin:" + os.environ["PATH"])
try:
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
    time.sleep(1)                               # it takes no taps in its first second
    tap(200, 380)
    ok("the popup closes by its button", ended(p) == 0)
finally:
    server.terminate()
    shutil.rmtree(T)
sys.exit(1 if failed else 0)
