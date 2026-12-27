#!/usr/bin/env python3
"""Runs the takeover test's page on a computer, in a nested screen, with stand-ins for Amazon's home and its events.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-takeover.py [folder for a picture]
There is no window manager here, so this checks the page's own logic. Whether it really comes back is for the Kindle to show.
"""
import ctypes as c, os, shutil, subprocess, sys, tempfile, time
import kindle_screen as ks
from kindle_screen import BAR, X, tap

LUA = os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT to a luajit program")
HERE = os.path.dirname(os.path.abspath(__file__))
T = tempfile.mkdtemp()
IK, TMP, RUN, LOG = T + "/us/inktop", T + "/tmp", T + "/tmp/inktop-takeover", T + "/tmp/inktop-takeover.log"
HOME, OTHER = "com.lab126.KPPMainApp", "com.lab126.browser"
failed = []


def write(path, text, mode=0o644):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)
    os.chmod(path, mode)


def read(path):
    try:
        return open(path).read()
    except OSError:
        return ""


def ok(what, good):
    print(("ok   " if good else "FAIL ") + what, flush=True)
    if not good:
        failed.append(what)
        print("     " + "\n     ".join(read(LOG).splitlines()[-14:]), flush=True)


def wait(test, seconds=5):
    end = time.time() + seconds
    while not test() and time.time() < end:
        time.sleep(0.05)
    return test()


def event(publisher, line):                     # what lipc-wait-event would print
    with open(T + "/ev." + publisher, "a") as f:
        f.write(line + "\n")


def app(name, tell=True):
    write(T + "/app", name)
    if tell:
        event("appmgrd", 'appActivating 1 "%s"' % name)


def cover():                                    # a black window over the whole page
    w = X.XCreateSimpleWindow(ks.d, ks.root, 0, BAR, 1072, 1448 - BAR, 0, 0, 0)
    X.XMapRaised(ks.d, w)
    X.XSync(ks.d, 0)
    return w


def gone(w):
    X.XDestroyWindow(ks.d, w)
    X.XSync(ks.d, 0)


def page_shows():                               # our page is white, the cover black
    im = ks.look()
    return im.getpixel((1000, 700)) > 128 and im.getpixel((20, 1300)) > 128


def clock_picture():
    return ks.look().crop((0, BAR + 130, 1072, BAR + 270)).tobytes()


def mark():
    return len(read(LOG))


def since(m, word):
    return word in read(LOG)[m:]


def processes():
    out = subprocess.run(["pgrep", "-f", T], capture_output=True, text=True).stdout.split()
    return [p for p in out if T in read("/proc/%s/cmdline" % p).replace("\0", " ") and int(p) != os.getpid()]


LAUNCHER = "tech.hackerdude.shell_integration.launcher"


def tap_in_library():                           # as on the Kindle: the launcher is in front for a moment, then Amazon's home again
    start()
    app(LAUNCHER); time.sleep(1.2); w = cover(); app(HOME)
    return w


def start(*args):
    subprocess.run(["sh", IK + "/takeover/run.sh"] + (list(args) or ["start"]), stdin=subprocess.DEVNULL)


for name in ("Xephyr", "setsid"):
    shutil.which(name) or sys.exit(name + " is missing")
X.XMapRaised.argtypes = X.XDestroyWindow.argtypes = [c.c_void_p, c.c_ulong]

root = HERE + "/.."
shutil.copytree(root + "/kindle/inktop/ui", IK + "/ui")
shutil.copy(root + "/kindle/inktop/device.conf", IK)
shutil.copytree(HERE + "/takeover", IK + "/takeover")
write(IK + "/takeover/apps.txt", "# test\nBrowser|echo browser >> %s/opened; sleep 1\n" % T)
write(IK + "/tools/luajit", "")
shutil.copy(LUA, IK + "/tools/luajit")
shutil.copy(root + "/kindle/inktop/tools.sh", IK)
write(T + "/bin/lipc-wait-event", '#!/bin/sh\nexec tail -n 0 -f "%s/ev.${4#com.lab126.}"\n' % T, 0o755)
write(T + "/bin/lipc-get-prop", '#!/bin/sh\ncat "%s/app"\n' % T, 0o755)
write(T + "/bin/lipc-set-prop", '#!/bin/sh\necho "$*" >> "%s/set"\n' % T, 0o755)
for p in ("appmgrd", "powerd", "volumd"):
    write(T + "/ev." + p, "")
write(T + "/root/proc/device-tree/compatible", "amzn,imx6sll-rex\0fsl\0")
write(T + "/root/etc/prettyversion.txt", "Kindle 5.15.1.1 (1 2)\n")
write(T + "/root/proc/mounts", "/dev/loop/0 /mnt/base-us vfat rw 0 0\n")
write(T + "/root/sys/class/udc/x/state", "not attached\n")
os.makedirs(TMP)
write(T + "/app", HOME)
wm = subprocess.Popen(["sleep", "300"])         # stands in for the window manager
write(T + "/bin/pidof", "#!/bin/sh\necho %d\n" % wm.pid, 0o755)
server = ks.open_screen()                       # before DISPLAY changes
os.environ.update(PATH=T + "/bin:" + os.environ["PATH"], DISPLAY=ks.SCREEN, INKTOP_HOME=IK, INKTOP_KOREADER=T + "/us/koreader",
                  INKTOP_TMP=TMP, INKTOP_ROOT=T + "/root")
rows = {"switch": 0, "Browser": 1, "Kindle home": 2}


def row(name):                                  # title 64, clock 64, then rows of 84
    return 500, BAR + ROWS + 84 * rows[name] + 42


try:
    app(LAUNCHER, tell=False); start()
    ok("it opens", wait(lambda: page_shows(), 8))
    ks.shrink(); app(LAUNCHER); time.sleep(0.6)
    w = cover(); app(HOME)                      # the launcher closes and Amazon's home covers the page once
    ok("it comes back once after the start", wait(page_shows, 4))
    gone(w); time.sleep(0.5)
    im = ks.look()                              # the first full-width line is the bottom of the first row
    lines = [y for y in range(BAR, 1200) if im.getpixel((300, y)) < 60 and im.getpixel((800, y)) < 60 and im.getpixel((60, y)) < 60]
    ROWS = lines[2] - BAR + 1 - 84
    if len(sys.argv) > 1:
        im.save(sys.argv[1] + "/takeover.png")
    ok("nothing is cut off at the bottom", im.crop((0, 1440, 1072, 1448)).getextrema()[0] > 200)
    time.sleep(7)                               # the start's own return is over by now

    m = mark(); w = cover(); app(OTHER); time.sleep(1.2); app(HOME); time.sleep(2.5)
    ok("only watching: it notes Amazon's home and stays away", not page_shows() and since(m, "no return: only watching"))
    m = mark(); gone(w); w = tap_in_library(); ok("tapping it again brings it back", wait(page_shows, 3) and len(processes()) < 20)
    ok("and starts no second copy", read(LOG).count("page starts") == 1)
    gone(w); time.sleep(0.6)

    tap(*row("switch")); ok("coming back can be turned on", wait(lambda: "coming back is now on" in read(LOG), 2)); time.sleep(8.5)
    w = cover(); app(OTHER); time.sleep(1.2); m = mark(); before = time.time(); app(HOME)
    ok("Amazon's home opens: it comes back within 2 s, with one jump", wait(page_shows, 2) and read(LOG)[m:].count("raise ") == 1)
    print("     after %.1f s" % (time.time() - before)); gone(w)
    m = mark(); app(OTHER); time.sleep(0.2); app(HOME); time.sleep(0.6); w = cover()
    ok("also when Amazon's home draws itself later than its event", wait(page_shows, 2)); gone(w); time.sleep(4.5)
    w = cover(); app(OTHER); time.sleep(3)
    ok("it leaves other apps alone", not page_shows())
    gone(w); app(HOME); time.sleep(4.5)
    w = cover(); event("appmgrd", 'appActivating 1 "%s"' % OTHER); event("appmgrd", 'appActivating 1 "%s"' % HOME)
    ok("an app that closes at once is not missed", wait(page_shows, 3)); gone(w); time.sleep(4.5)

    # KOReader has no window: ours stays in front, and what we draw would appear on the book. It pauses the window manager.
    wm.send_signal(19)
    m = mark(); time.sleep(10.5); still = clock_picture(); time.sleep(10.5)
    ok("the clock stands still while KOReader runs", clock_picture() == still and since(m, "stands still: KOReader runs"))
    w = cover(); app(OTHER); time.sleep(0.3); app(HOME); time.sleep(2)
    ok("it does not come back while KOReader runs", not page_shows() and since(m, "waiting: KOReader runs") and not since(m, "raise"))
    wm.send_signal(18)
    ok("but does as soon as KOReader has ended", wait(page_shows, 4) and read(LOG)[m:].count("raise ") == 1); gone(w); time.sleep(4.5)

    m = mark(); event("powerd", "goingToScreenSaver 2"); time.sleep(0.5); w = cover(); app(OTHER); time.sleep(0.3); app(HOME); time.sleep(2)
    ok("nor while the Kindle is locked", not page_shows() and since(m, "waiting: locked"))
    event("powerd", "outOfScreenSaver 1"); ok("but after unlocking", wait(page_shows, 3)); gone(w); time.sleep(4.5)
    m = mark(); event("volumd", "driveModeStateChanged 1"); time.sleep(0.5); w = cover(); app(OTHER); time.sleep(0.3); app(HOME); time.sleep(2)
    ok("nor while a computer has the drive", not page_shows() and since(m, "waiting: a computer"))
    event("volumd", "driveModeStateChanged 0"); ok("but afterwards", wait(page_shows, 3)); gone(w); time.sleep(4.5)

    m = mark(); w = tap_in_library(); wait(page_shows, 3); gone(w); time.sleep(0.8); tap(*row("Browser")); time.sleep(0.4); w = cover(); time.sleep(1.5)
    ok("an app opened right after coming back is not covered", since(m, "tapped Browser") and not page_shows()); gone(w); time.sleep(0.6)
    wait(lambda: since(m, "ended Browser"), 3); m = mark(); tap(*row("Browser")); ok("a row opens its app", wait(lambda: "browser" in read(T + "/opened"), 2))
    ok("and its end is noted", wait(lambda: since(m, "ended Browser"), 4))
    tap(*row("Kindle home"))
    ok("Kindle home opens Amazon's", wait(lambda: "app://com.lab126.booklet.home" in read(T + "/set"), 2))
    ok("and the page steps aside", wait(lambda: not page_shows(), 2))
    m = mark(); w = cover(); app(OTHER); time.sleep(0.3); app(HOME); time.sleep(2.5)
    ok("and it stays away", not page_shows() and since(m, "no return: paused"))
    gone(w); w = tap_in_library(); ok("until it is tapped in the library", wait(page_shows, 3)); gone(w); time.sleep(8.5)

    m = mark(); app(OTHER); time.sleep(0.2); app(HOME)
    covers = []
    for _ in range(60):
        covers.append(cover()); time.sleep(0.35)
        if since(m, "return FAILED"):
            break
    time.sleep(1.5)
    ok("in a fight with another window it stops after a few jumps", since(m, "return FAILED") and read(LOG)[m:].count("raise ") <= 4 and not page_shows())
    for w in covers:
        gone(w)
    start("stop")
    ok("stop ends everything it started", wait(lambda: not processes(), 4) and not os.path.exists(RUN))
    ok("the log is kept", "page ended with 0" in read(IK + "/takeover/log.txt"))

    start(); wait(lambda: "page starts" in read(LOG), 5); time.sleep(1)
    subprocess.run(["pkill", "-KILL", "-f", RUN + "/luajit"]); ok("after a crash nothing is left", wait(lambda: not processes(), 4) and not os.path.exists(RUN))
    write(T + "/root/etc/prettyversion.txt", "Kindle 5.99 (1 2)\n"); start(); time.sleep(3)
    ok("on another firmware it only says so", page_shows() and "event" not in read(LOG) and not any("tail" in read("/proc/%s/cmdline" % p) for p in processes()))
    start("stop")
finally:
    subprocess.run(["sh", IK + "/takeover/run.sh", "stop"], capture_output=True)
    for p in processes():
        subprocess.run(["kill", "-KILL", p])
    wm.kill(); server.terminate(); shutil.rmtree(T, ignore_errors=True)
sys.exit(bool(failed))
