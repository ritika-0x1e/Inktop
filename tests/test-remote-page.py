#!/usr/bin/env python3
"""Runs Remote's page on a computer, in a nested screen, with real taps. It does not test a real Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-remote-page.py [folder for pictures]
Here connect.sh is a stand-in that only notes what it was asked, and this test writes the state file.
test-connect.sh page runs it with the real connect.sh instead (--live).
"""
import os, shutil, signal, subprocess, sys, tempfile, time
import kindle_screen
from kindle_screen import BAR, finger, shrink, tap

LUA = os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT to a luajit program")
HERE = os.path.dirname(os.path.abspath(__file__))
LIVE = "--live" in sys.argv
folders = [a for a in sys.argv[1:] if a != "--live"]
T = tempfile.mkdtemp()
PICTURES = folders[0] if folders else T
TMP = os.environ["INKTOP_TMP"] if LIVE else T + "/tmp"
STATE = TMP + "/inktop-remote.state"
failed, page = [], None


def ok(what, good):
    print(("ok   " if good else "FAIL ") + what, flush=True)
    if not good:
        failed.append(what)
        print("     page: " + read(T + "/trace").replace("\n", "\n     "))
        print("     state: " + read(STATE).replace("\n", "\n     "))


def read(path):
    try:
        return open(path).read()
    except OSError:
        return ""


def lines():
    return [l.split("\t") for l in read(T + "/trace").splitlines()]


def shows(*words):
    return all(w in read(T + "/trace") for w in words)


def buttons():
    return [l[1] for l in lines() if l[0] == "button"]


def popup():
    return [l.split("\t") for l in read(T + "/trace.popup").splitlines()]


def press_popup(label):                        # no window manager here, so the popup is in the corner
    b = next(l for l in popup() if l[0] == "button" and l[1] == label)
    tap(int(float(b[2])), int(float(b[3])))


def allowed(*names):
    os.makedirs(os.environ["INKTOP_HOME"] + "/keys", exist_ok=True)
    with open(os.environ["INKTOP_HOME"] + "/keys/authorized_keys", "w") as f:
        for n, name in enumerate(names):
            f.write("ssh-ed25519 %s %s\n" % (key_of(n), name))


key_of = lambda n: "AAAAC3NzaC1lZDI1NTE5AAAAI" + "%043d" % n


def wait(test, seconds=4):
    end = time.time() + seconds
    while not test() and time.time() < end:
        time.sleep(0.05)
    return test()


def where(label):
    b = next(l for l in lines() if l[0] in ("button", "tap") and l[1].startswith(label))
    return int(float(b[2])), BAR + int(float(b[3]))


def press(label):
    time.sleep(0.8)                             # new buttons take no taps for half a second
    tap(*where(label))


def picture(name):
    time.sleep(0.3)
    kindle_screen.look(os.path.join(PICTURES, "remote-" + name + ".png"))


def fits():
    v = {l[0]: float(l[1]) for l in lines() if l[0] in ("room", "spare")}
    return v["room"] >= 20 and v["spare"] >= 40


def open_page(**more):
    global page
    for f in ("/trace", "/trace.drawn"):
        if os.path.exists(T + f):
            os.remove(T + f)
    page = subprocess.Popen(["sh", os.environ["INKTOP_HOME"] + "/ui/open.sh", "remote"], env=dict(os.environ, **more))
    wait(lambda: os.path.exists(T + "/trace.drawn"), 6)
    shrink()
    time.sleep(0.4)


def closed(seconds=3):
    try:
        return page.wait(seconds) == 0
    except subprocess.TimeoutExpired:
        return False


def state(name, pid=None, **values):
    body = "at=%s\nstate=%s\npid=%s\n" % (open("/proc/uptime").read().split()[0], name, pid or helper.pid)
    body += "".join("%s=%s\n" % v for v in values.items())
    with open(STATE + ".new", "w") as f:
        f.write(body)
    os.rename(STATE + ".new", STATE)


def on(laptops=0, **more):
    ends = "" if laptops else int(float(open("/proc/uptime").read().split()[0])) + 1800
    state("on", **{**dict(address="192.0.2.10", wifi="Home network", laptops=laptops, ends=ends, minutes=30, link="wifi"), **more})


asked = lambda: read(T + "/asked").split()
wifi = lambda name: open(T + "/wifi", "w").write(name + "\n")


def with_stand_in():
    wifi("Home network")
    open_page(INKTOP_WIFI_SECONDS="3")
    ok("off: it says what Remote does, and the Wi-Fi", shows("Remote is off", "open a terminal", "Wi-Fi\tHome network", "Allowed laptops\tNone"))
    ok("off: Turn on and Close", buttons() == ["Close", "Turn on"] and fits())
    picture("off")
    wifi("")
    ok("off: the Wi-Fi row keeps up", wait(lambda: shows("Not connected"), 8))
    wifi("Home network")
    press("Turn on")
    ok("starting: no buttons, before connect.sh has answered", wait(lambda: shows("Starting...") and not buttons(), 1))
    picture("starting")
    tap(800, 1388); tap(800, 1388); tap(200, 1388); time.sleep(0.5)
    ok("starting: more taps are ignored", asked() == ["on"] and page.poll() is None)
    state("starting"); time.sleep(1.2)
    on()
    ok("on: command, Wi-Fi, laptops and end time",
       wait(lambda: shows("Remote is on", "./laptop/connect.sh 192.0.2.10", "Home network", "No laptop", "if no laptop connects", "Allowed laptops\tNone")))
    clock = time.strftime("%H:%M", time.localtime(time.time() + 1800))
    before = time.strftime("%H:%M", time.localtime(time.time() + 1798))
    ok("on: the end time is half an hour from now", shows("At " + clock) or shows("At " + before))
    ok("on: Turn off, and Close, keep it on", buttons() == ["Close, keep it on", "Turn off"] and fits())
    picture("on")
    time.sleep(1.2)
    open(T + "/trace.drawn", "w").close()
    time.sleep(2.5)
    ok("on: nothing is drawn while nothing changes", read(T + "/trace.drawn") == "")
    on(1)
    ok("on: a laptop connects", wait(lambda: shows("Connected\t1 laptop", "30 min after the last one leaves")))
    ok("on: the buttons stay the same", buttons() == ["Close, keep it on", "Turn off"])
    (x1, y1), (x2, y2) = where("Close"), where("Turn off")
    ok("on: two buttons side by side, each half of the page", y1 == y2 and x2 - x1 > 480 and abs(x1 + x2 - 1072) <= 2)
    picture("on-1-laptop")
    drawn = [int(l.split()[1]) for l in read(T + "/trace.drawn").splitlines()]
    ok("on: only the changed parts are drawn again", drawn and min(drawn) > 300)
    on(2)
    ok("on: a second laptop", wait(lambda: shows("Connected\t2 laptops")))
    on(0)
    ok("on: they leave", wait(lambda: shows("Connected\tNo laptop")))
    end = int(float(open("/proc/uptime").read().split()[0])) + 170
    on(waiting=end, until=end + 5000); at = [time.strftime("%H:%M", time.localtime(time.time() + 170 + d)) for d in (-2, -1, 0, 1)]
    ok("waiting: it says so, until when and for which Wi-Fi", wait(lambda: shows("Remote is waiting", "Waiting for\tHome network")) and any(shows("comes back before " + t) for t in at) and not shows("laptop/connect.sh"))
    ok("waiting: it can be turned off, and the page fits", buttons() == ["Close, keep it on", "Turn off"] and fits()); picture("waiting")
    on(); ok("the Wi-Fi is back: on again", wait(lambda: shows("Remote is on", "./laptop/connect.sh 192.0.2.10")))

    x, y = where("Turn off")
    finger(x, y, 1)
    on(1)
    wait(lambda: shows("1 laptop"))
    finger(x, y, 0)
    ok("a laptop connecting under the finger does not spoil the tap", wait(lambda: asked() == ["on", "off"]))
    ok("stopping: it says so, no buttons", wait(lambda: shows("Turning off...") and not buttons()))
    state("off", reason="", hint="", clock="12:34")
    ok("off by tap: no reason is shown", wait(lambda: shows("Remote is off")) and not shows("It turned off"))
    state("off", reason="", hint="", clock="12:34", replug=1)
    ok("off with the cable still in: it says to plug it in again", wait(lambda: shows("unplug it and plug it in again")) and fits())

    on(); wait(lambda: shows("Remote is on")); time.sleep(0.8)
    x, y = where("Turn off")
    state("off", reason="Wi-Fi was lost.", hint="", clock="15:42")
    ok("off by itself: the reason and the time", wait(lambda: shows("It turned off at 15:42. Wi-Fi was lost.")) and fits())
    tap(x, y); time.sleep(0.4)
    ok("a tap meant for the old button does not hit the new one", asked() == ["on", "off"])
    picture("off-by-itself")

    state("problem", reason="The cable is connected to a computer.", hint="Eject the Kindle there, unplug it, then try again.")
    ok("problem: what and what to do", wait(lambda: shows("did not start", "cable is connected", "Eject")) and buttons() == ["Close", "Try again"])
    picture("problem")
    press("Try again")
    ok("problem: Try again starts it", wait(lambda: asked() == ["on", "off", "on"]) and shows("Starting..."))
    state("problem", reason="You.", hint="This could not be undone: firewall. Restart the Kindle: hold power about 40 seconds.", stuck=1)
    ok("problem: it admits what is left", wait(lambda: shows("not fully off", "firewall", "40 seconds")))
    press("Try again")
    ok("problem: then Try again turns off, not on", wait(lambda: asked()[-1] == "off" and len(asked()) == 4))
    state("off"); wait(lambda: shows("Remote is off"))
    press("Close")
    ok("Close closes the page", closed())

    on(1, wifi="A network with a very long name that does not fit on one line at all")
    open_page()
    ok("opened again while on: it shows on", shows("Remote is on", "1 laptop") and fits())
    picture("on-long-name")
    press("Close, keep it on")
    ok("Close, keep it on asks nothing of connect.sh", closed() and len(asked()) == 4)

    state("problem", reason="Old news.", hint="")
    open_page()
    ok("an old problem is not shown when the page is opened", shows("Remote is off") and not shows("Old news"))
    on(pid=999999999)
    ok("if the background part died, the rest is turned off", wait(lambda: asked()[-1] == "off" and shows("Turning off...")))
    state("off", reason="Remote had stopped by itself.", hint="What was left of it is cleaned up.", clock="16:00")
    ok("and it says so", wait(lambda: shows("stopped by itself", "cleaned up")))
    page.kill(); closed()

    open_page(INKTOP_PATIENCE="2")
    press("Turn on")
    ok("if connect.sh never answers, it says so", wait(lambda: shows("did not answer") and buttons() == ["Close", "Try again"], 6))
    page.terminate(); closed()
    time_limit()
    laptops_list()
    cable()
    popups()


def time_limit():
    up = lambda: float(open("/proc/uptime").read().split()[0])
    at = lambda s: [time.strftime("%H:%M", time.localtime(time.time() + s + d)) for d in (-2, -1, 0, 1)]
    until = int(up()) + 5000
    on(until=until)
    open_page()
    ok("limit: when it turns off", any(shows("Turns off at " + t) for t in at(5000)) and fits())
    ok("limit: the 30 minutes without a laptop are still there", shows("if no laptop connects"))
    picture("on-time-limit")
    on(1, until=until)
    ok("limit: a laptop does not change it", wait(lambda: shows("1 laptop", "30 min after")) and any(shows("Turns off at " + t) for t in at(until - up())) and fits())
    with open(T + "/trace.shift", "w") as f:
        f.write("7200")
    ok("limit: after the clock was changed, the time shown follows it", wait(lambda: any(shows("Turns off at " + t) for t in at(until - up() + 7200)), 5))
    os.remove(T + "/trace.shift")
    ok("limit: and back", wait(lambda: any(shows("Turns off at " + t) for t in at(until - up())), 5))
    state("off", reason="Remote was on for 2 hours and turned off.", hint="", clock="16:35")
    ok("limit: after it, the page says why", wait(lambda: shows("Remote is off", "Remote was on for 2 hours and turned off")) and fits())
    ok("limit: it does not turn on again by itself", (time.sleep(2) or shows("Remote is off")) and "Turn on" in buttons())
    picture("off-time-limit")
    press("Turn on"); os.chmod(TMP, 0o555)
    ok("a full /tmp: the page says so, and what to do", wait(lambda: shows("/tmp, is full", "Restart the Kindle"), 9) and fits())
    os.chmod(TMP, 0o755)
    picture("tmp-full")
    page.terminate(); closed()


def laptops_list():
    n = len(asked())
    allowed("study", "a-laptop-with-a-long-name-32-chars", "")
    state("off")
    open_page()
    ok("list: the number of allowed laptops", shows("Allowed laptops\t3"))
    press("Allowed laptops")
    ok("list: every laptop by name", wait(lambda: shows("study", "a-laptop-with", "No name", "Tap one to remove")) and buttons() == ["Back"] and fits())
    picture("list")
    press("study")
    ok("list: it asks before removing", wait(lambda: shows("Remove this laptop?", "study")) and buttons() == ["Cancel", "Remove"] and fits())
    picture("remove")
    press("Cancel")
    ok("list: Cancel removes nothing", wait(lambda: shows("Tap one")) and len(asked()) == n)
    press("study"); wait(lambda: shows("Remove this")); press("Remove")
    ok("list: Remove asks connect.sh for the right one", wait(lambda: asked()[n:] == ["remove", key_of(0)]) and wait(lambda: shows("Tap one")))
    allowed(*["laptop-%02d" % i for i in range(20)])
    ok("list: many laptops come in pages", wait(lambda: "Page 1 of 3" in " ".join(buttons()), 8) and shows("laptop-08") and not shows("laptop-09") and fits())
    picture("list-pages")
    press("Page 1")
    ok("list: the next page", wait(lambda: shows("laptop-09", "laptop-17") and not shows("laptop-08")))
    press("Page 2"); wait(lambda: shows("laptop-19")); press("Page 3")
    ok("list: after the last page comes the first", wait(lambda: shows("laptop-00")))
    state("off", reason="Wi-Fi was lost.", clock="10:00"); time.sleep(1.3)
    press("Back")
    ok("list: Back shows what is true now", wait(lambda: shows("Remote is off", "Wi-Fi was lost")))
    press("Close"); closed()
    allowed()


def cable():
    n = len(asked())
    state("off")
    open_page()
    ok("cable: Wi-Fi is the first choice", shows("Connect over\tWi-Fi"))
    press("Connect over")
    ok("cable: one tap changes it, and says to unplug first", wait(lambda: shows("Connect over\tUSB cable", "Unplug the cable")) and fits())
    picture("off-cable")
    press("Turn on")
    ok("cable: Turn on uses it", wait(lambda: asked()[n:] == ["on", "cable"]))
    on(link="cable", wifi="", address="192.168.15.244")
    ok("cable: on, with its own command", wait(lambda: shows("./laptop/connect.sh cable", "Connect over\tUSB cable", "Plug the cable in")) and fits())
    ok("a normal start says nothing about the power button", not shows("power button"))
    picture("on-cable")
    on(link="cable", wifi="", address="192.168.15.244", button="off")
    ok("cable: on, and it says when the power button does not lock", wait(lambda: shows("The power button does not lock the Kindle while Remote is on")) and fits())
    picture("on-button-off")
    page.kill(); closed()


def popups():
    def ask(seconds=30):
        for f in ("/trace.popup", "/trace.popup.drawn", "/answer"):
            if os.path.exists(T + f):
                os.remove(T + f)
        p = subprocess.Popen([TMP + "/inktop-ui/luajit", TMP + "/inktop-ui/approve.lua", "a-laptop-with-a-long-name-32-char", "012345", T + "/answer", str(seconds)])
        wait(lambda: os.path.exists(T + "/trace.popup.drawn"))
        return p

    def result(p, seconds=3):
        try:
            return p.wait(seconds)
        except subprocess.TimeoutExpired:
            p.kill()
            return "still open"

    p = ask()
    ok("popup: name, code, and three buttons", "Code\t012 345" in read(T + "/trace.popup") and [l[1] for l in popup() if l[0] == "button"] == ["Deny", "Allow once", "Always allow"])
    v = {l[0]: float(l[1]) for l in popup() if l[0] in ("room", "spare")}
    ok("popup: everything fits", v["room"] >= 20 and v["spare"] >= 24)
    press_popup("Always allow"); time.sleep(0.3)
    ok("popup: a tap in its first second does nothing", p.poll() is None)
    picture("popup")
    time.sleep(0.8); press_popup("Always allow")
    ok("popup: Always allow", result(p) == 11)
    p = ask(); time.sleep(1.2); press_popup("Allow once")
    ok("popup: Allow once", result(p) == 10)
    p = ask(); time.sleep(1.2); press_popup("Deny")
    ok("popup: Deny", result(p) == 12)
    ok("popup: no answer means Deny", result(ask(2), 5) == 12)
    p = ask(); open(T + "/answer", "w").close()
    ok("popup: it closes when a terminal has answered", result(p) == 13)


def live():
    """The real connect.sh, SSH server and laptop script. test-connect.sh has set everything up."""
    open_page()
    ok("page: off", shows("Remote is off", "Test network"))
    press("Turn on")
    ok("page: Turn on really turns it on", wait(lambda: shows("Remote is on", os.environ["IP"]), 15))
    subprocess.run(os.environ["TEST_TRUST"], shell=True)
    laptop = lambda: subprocess.Popen(["sh", HERE + "/../laptop/connect.sh", os.environ["IP"], "sleep 60"], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    one, two = laptop(), laptop()
    ok("page: a laptop with two sessions counts once", wait(lambda: shows("Connected\t1 laptop"), 8) and time.sleep(2) is None and shows("Connected\t1 laptop"))
    os.killpg(one.pid, signal.SIGTERM); os.killpg(two.pid, signal.SIGTERM)      # as when their terminals are closed
    ok("page: it notices that the laptop left", wait(lambda: shows("Connected\tNo laptop"), 8))
    # A laptop that is not on the list asks. The popup opens over the page.
    env = dict(os.environ, HOME=T + "/home2"); os.mkdir(T + "/home2")
    run = lambda: subprocess.Popen(["setsid", "sh", HERE + "/../laptop/connect.sh", os.environ["IP"], "echo let in"], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    new = run()
    ok("page: a new laptop opens the popup", wait(lambda: os.path.exists(T + "/trace.popup.drawn"), 10))
    time.sleep(1.2); press_popup("Always allow")
    out = new.communicate("y\n", 15)[0]
    code = next((l[2] for l in popup() if l[1] == "Code"), "?")
    ok("page: both show the same code, and it gets in", "Code: " + code in out and "let in" in out)
    ok("page: it is on the list now", wait(lambda: shows("Allowed laptops\t2"), 8))
    out = run().communicate("", 15)[0]
    ok("page: the next time it does not ask", out.strip() == "let in")
    page.send_signal(signal.SIGKILL); closed()
    status = lambda: subprocess.run(["sh", os.environ["INKTOP_HOME"] + "/connect.sh", "status"], capture_output=True, text=True).stdout.strip()
    ok("page: a crash leaves Remote on", status() == "on")
    open_page()
    ok("page: opened again, it shows on", shows("Remote is on"))
    press("Close, keep it on")
    ok("page: closing leaves Remote on", closed() and time.sleep(2) is None and status() == "on")
    open_page()
    one = laptop()
    wait(lambda: shows("Connected\t1 laptop"), 8)
    press("Turn off")
    ok("page: Turn off ends an open session", wait(lambda: shows("Remote is off"), 15) and one.wait(5) != 0 and status() == "off")
    ok("page: without giving a reason", not shows("It turned off"))
    press("Turn on")
    ok("page: on again", wait(lambda: shows("Remote is on"), 15))
    with open(os.environ["T"] + "/addr", "w") as f:
        f.write("127.0.7.99\n")
    ok("page: a changed address shows off, with the reason", wait(lambda: shows("Remote is off", "address changed"), 15))
    press("Close")
    ok("page: closes", closed())


signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))
server = kindle_screen.open_screen()
helper = subprocess.Popen(["sh", "-c", "while :; do sleep 1; done", "connect.sh"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)      # looks like connect.sh to the page
try:
    os.environ.update(DISPLAY=kindle_screen.SCREEN, INKTOP_UI_TRACE=HERE + "/ui-trace.lua", INKTOP_UI_TRACE_TO=T + "/trace")
    if not LIVE:
        shutil.copytree(HERE + "/../kindle/inktop", T + "/inktop")
        shutil.copytree(HERE + "/../docs/design/icons", T + "/inktop/icons")
        os.makedirs(T + "/koreader"); os.mkdir(TMP)
        shutil.copy(LUA, T + "/koreader/luajit")
        with open(T + "/inktop/connect.sh", "w") as f:
            f.write('#!/bin/sh\ncase "$1" in wifi) cat "%s/wifi" ;; *) for a; do echo "$a"; done >> "%s/asked" ;; esac\n' % (T, T))
        os.environ.update(INKTOP_HOME=T + "/inktop", INKTOP_KOREADER=T + "/koreader", INKTOP_TMP=TMP)
    live() if LIVE else with_stand_in()
    ok("nothing was written to the error log", read(TMP + "/inktop-ui.log") == "")
finally:
    if page and page.poll() is None:
        page.kill()
    helper.kill()
    server.terminate()
    shutil.rmtree(T)
sys.exit(1 if failed else 0)
