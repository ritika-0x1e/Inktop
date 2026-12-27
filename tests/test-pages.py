"""Tests when a page ends, stays or rests, with every page of Inktop. See fake_kindle.py and docs/ui.md, "a page ends with its window".

Usage: INKTOP_TEST_LUAJIT=/path/to/luajit python3 tests/test-pages.py [part]
"""
import importlib.util
from fake_kindle import *
import fake_kindle as fk
spec = importlib.util.spec_from_file_location("test_files", HERE + "/test-files.py")
tf = importlib.util.module_from_spec(spec); spec.loader.exec_module(tf)

X.XUnmapWindow.argtypes = [c.c_void_p, c.c_ulong]
PAGES = ["remote", "note", "browser", "dashboard", "files", "gallery", "saved", "system"]
HALF = PAGES
X.XMapWindow.argtypes = [c.c_void_p, c.c_ulong]
os.environ["INKTOP_LOOK_SECONDS"] = "1"         # how often a covered page looks for its home; and as long to be sure
errors = T + "/errors"


def windows():                                  # ours and others, the top one first
    X.XSetErrorHandler(ks._quiet)
    r, p, kids, n = c.c_ulong(), c.c_ulong(), c.POINTER(c.c_ulong)(), c.c_uint()
    X.XQueryTree(ks.d, ks.root, c.byref(r), c.byref(p), c.byref(kids), c.byref(n))
    found = []
    for k in reversed(kids[:n.value]):
        a = ks.Attributes()
        if X.XGetWindowAttributes(ks.d, k, c.byref(a)) and a.mapped == 2:
            found.append(k)
    return found


def alive(name):                                # the programs that show this page
    end = "/note.lua" if name == "note" else "/%s.lua" % name
    return [p for p in processes("luajit ") if read("/proc/%d/cmdline" % p).split("\0")[1:2] and read("/proc/%d/cmdline" % p).split("\0")[1].endswith(end)]


def launch(name, **env):
    env = dict(os.environ, **{k: str(v) for k, v in env.items()})
    how = ["ui/open.sh", "remote"] if name == "remote" else ["app.sh", "nothing" if name == "note" else name]
    return subprocess.Popen(["sh", IK + "/" + how[0], how[1]], stdin=subprocess.DEVNULL, stderr=open(errors, "a"), env=env)


def start(name, **env):                         # returns the script's process and the page's
    if os.path.exists(T + "/trace.drawn"):
        os.remove(T + "/trace.drawn")
    before = alive(name)
    p = launch(name, **env)
    wait(lambda: os.path.exists(T + "/trace.drawn") and [q for q in alive(name) if q not in before], 8) or ok(name + " opens", False)
    ks.shrink(); time.sleep(0.4)
    if name == "dashboard":
        wait(lambda: not shows("Drawing..."), 6)
    new = [q for q in alive(name) if q not in before]
    return p, new[0] if new else 0


def end(p, name):                               # tidy up between two checks
    for q in alive(name):
        os.kill(q, signal.SIGKILL)
    p.wait(5)
    wait(lambda: not windows(), 3)


def home():                                     # stands in for the home that opened a page. Returns it, and what the page gets
    h = subprocess.Popen(["sleep", "600"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return h, "%d-%s" % (h.pid, read("/proc/%d/stat" % h.pid).rsplit(") ", 1)[1].split()[19])


def quit_home(h):
    h.kill(); h.wait()


def used(pid):                                  # processor time so far, in milliseconds
    return int(read("/proc/%d/schedstat" % pid).split()[0]) / 1e6


def every(what, fn):                            # one line for all pages, and which of them failed
    bad = [n for n in HALF if not fn(n)]
    ok("%s: %s%s" % (what, ", ".join(HALF), ". NOT " + ", ".join(bad) if bad else ""), not bad)


def part_destroyed():
    def check(name):
        p, q = start(name)
        gone(windows()[0])
        good = wait(lambda: p.poll() is not None and not alive(name), 3)
        good = wait(lambda: not processes("lipc-wait-event") and not processes("ev."), 3) and good
        end(p, name)
        return good
    every("the window is destroyed by something else: the page ends, with everything it started to wait", check)


def part_popup():
    ans = T + "/answer"
    p, q = start("remote")
    b = subprocess.Popen([TMP + "/inktop-ui/luajit", TMP + "/inktop-ui/approve.lua", "a-laptop", "012345", ans, "30"], stderr=open(errors, "a"))
    wait(lambda: len(windows()) == 2, 5); time.sleep(0.5)
    gone(windows()[0])
    ok("the question about a new laptop is destroyed: that means Deny", b.wait(5) == 12)
    time.sleep(0.5); ok("and the page below stays", alive("remote") == [q] and len(windows()) == 1)
    end(p, "remote")


def part_twice():
    def check(name):
        p, q = start(name)
        p2, q2 = start(name)
        good = wait(lambda: p.poll() is not None, 4) and alive(name) == [q2] and len(windows()) == 1
        end(p2, name)
        return good
    every("opened twice: the older one ends, the new one shows", check)

    def together(name):
        ps = [launch(name) for _ in range(4)]
        good = wait(lambda: sum(p.poll() is None for p in ps) == 1 and len(alive(name)) == 1, 12)
        time.sleep(0.8)
        good = good and len(alive(name)) == 1 and wait(lambda: len(windows()) == 1, 3)
        for p in ps:
            end(p, name)
        return good
    every("four at the same moment: one is left", together)


def part_same():
    p, q = start("files")
    os.kill(q, signal.SIGSTOP)
    p2, q2 = start("files"); ok("an older copy that hangs is ended too", wait(lambda: alive("files") == [q2], 5))
    p3, q3 = start("gallery"); ok("another page ends nothing", alive("files") == [q2] and alive("gallery") == [q3])
    other = T + "/elsewhere"
    shutil.copytree(TMP + "/inktop-app-files", other)
    x = subprocess.Popen([other + "/luajit", other + "/files.lua"], stdin=subprocess.DEVNULL)
    time.sleep(1)
    p4, q4 = start("files"); ok("nor does the same file in another folder", x.poll() is None and p2.wait(5) is not None)
    x.kill(); x.wait(); end(p4, "files"); end(p3, "gallery")

    write(IK + "/commands/slow.sh", "#!/bin/sh\n# Name: Aslow\nsleep 74\n")
    p, q = start("saved"); press("row|", 0.7); time.sleep(1.2)
    busy = subprocess.run(["pgrep", "-xf", "sleep 74"], capture_output=True).returncode == 0
    p2, q2 = start("saved"); time.sleep(0.5)
    ok("a command that the older copy ran is stopped, as with Close", busy and subprocess.run(["pgrep", "-xf", "sleep 74"], capture_output=True).returncode == 1)
    end(p2, "saved")


def part_home():
    def check(name):
        h, by = home()
        p, q = start(name, INKTOP_OPENED_BY=by)
        w = cover(); time.sleep(3)
        good = alive(name) == [q]               # the home is there
        gone(w); time.sleep(0.3); quit_home(h); time.sleep(3)
        good = good and alive(name) == [q]      # it is in front
        cover_again = cover()
        good = wait(lambda: p.poll() is not None and not alive(name), 6) and good
        gone(cover_again); end(p, name)
        return good
    every("the home is gone: a page in front stays, and ends when it is covered; covered with the home there it stays", check)


def part_real_home():
    subprocess.Popen(["sh", IK + "/home/home.sh", "open"], stdin=subprocess.DEVNULL).wait(10)
    wait(lambda: shows("Files"), 6); time.sleep(0.5); ks.shrink(); time.sleep(0.5)
    first = alive("home")
    gone(windows()[0]); ok("the home's window is destroyed: the home starts again", wait(lambda: alive("home") and alive("home") != first, 6))
    app(AMAZON); wait(lambda: windows(), 5); time.sleep(3); ks.shrink(); time.sleep(0.5)
    run = [p for p in processes("home.sh run")]
    said = read("/proc/%d/environ" % alive("home")[0]).split("\0")
    by = [v.split("=", 1)[1] for v in said if v.startswith("INKTOP_OPENED_BY=")]
    ok("the home gives its script's number to the pages", by and int(by[0].split("-")[0]) in run)
    p, q = start("files", INKTOP_OPENED_BY=by[0]); time.sleep(2.5)
    for n in run + alive("home"):
        try:
            os.kill(n, signal.SIGKILL)
        except OSError:
            pass
    time.sleep(3); ok("the home is killed: the page in front stays", alive("files") == [q])
    w = cover(); ok("covered, it ends", wait(lambda: not alive("files"), 6)); gone(w)


def part_locked():
    h, by = home()
    p, q = start("files", INKTOP_OPENED_BY=by)
    press("New", 0.7); time.sleep(0.7)
    tf.typing("abc")
    time.sleep(0.4); text = read(T + "/trace"); ok("something is typed", "abc" in text)
    quit_home(h)                                # the hardest case: the home is gone as well
    lock(True, tell=False); w = cover(); time.sleep(5)
    ok("locked, and the home gone: the page stays, also when the event is late", alive("files") == [q])
    lock(True); time.sleep(3); ok("and with the event", alive("files") == [q])
    gone(w); lock(False); time.sleep(2.5)
    ok("after unlocking the same page is there, with what was typed", alive("files") == [q] and read(T + "/trace") == text)
    tf.typing("d"); ok("and typing goes on", wait(lambda: shows("abcd"), 2))
    write(T + "/prop.state", ""); w = cover(); time.sleep(5); ok("no answer whether it is locked: it stays", alive("files") == [q])
    write(T + "/prop.state", "active\n"); ok("with an answer it ends", wait(lambda: not alive("files"), 6)); gone(w); end(p, "files")

    h, by = home()
    p, q = start("system", INKTOP_OPENED_BY=by); quit_home(h)
    lock(True); w = cover(); time.sleep(3); lock(False); time.sleep(0.6); gone(w); time.sleep(3)
    ok("unlocked a moment before the lock screen goes: it stays", alive("system") == [q]); end(p, "system")


def part_front():
    def dialog(name):                           # the keyboard, or a dialog: a part of the page is still seen
        h, by = home()
        p, q = start(name, INKTOP_OPENED_BY=by); quit_home(h)
        before = read(T + "/trace")
        k = X.XCreateSimpleWindow(ks.d, ks.root, 0, 900, 1072, 548, 0, 0, 0); X.XMapRaised(ks.d, k); X.XSync(ks.d, 0)
        time.sleep(3.5)
        good = alive(name) == [q]
        gone(k); time.sleep(0.4)
        good = good and alive(name) == [q] and (name == "system" or read(T + "/trace") == before)
        end(p, name)
        return good
    every("a keyboard or a dialog in front, with the home gone: the page stays as it was", dialog)


def part_hidden():
    def check(name):                            # not known to be different from locked, so it never ends a page
        h, by = home()
        p, q = start(name, INKTOP_OPENED_BY=by)
        w = windows()[0]
        X.XUnmapWindow(ks.d, w); X.XSync(ks.d, 0); time.sleep(3.5)
        good = alive(name) == [q]
        X.XMapWindow(ks.d, w); X.XSync(ks.d, 0); time.sleep(0.5)
        good = good and alive(name) == [q] and windows() == [w]
        quit_home(h); X.XUnmapWindow(ks.d, w); X.XSync(ks.d, 0)
        good = wait(lambda: not alive(name), 6) and good
        end(p, name)
        return good
    every("hidden: it stays while its home is there, and ends when that is gone", check)


def part_time():
    os.environ.pop("INKTOP_LOOK_SECONDS")       # as on the Kindle
    h, by = home()

    def check(name):
        p, q = start(name, INKTOP_OPENED_BY=by); time.sleep(1.5)
        w = cover(); time.sleep(1.5)
        least = 1e9
        for _ in range(4):                      # what is repeated shows every time; what only comes late, on a busy computer, does not
            a = used(q); time.sleep(3); least = min(least, used(q) - a)
            if least < 0.3:
                break
        print("     %s, covered: %.2f ms in 3 s" % (name, least))
        gone(w); end(p, name)
        return least < 0.3
    every("a covered page uses no processor time", check)
    quit_home(h)


def part_rest():
    write(IK + "/connect.sh", '#!/bin/sh\necho x >> "%s/asked"; echo Test network\n' % T)
    asked = lambda: read(T + "/asked").count("x")
    state = TMP + "/inktop-remote.state"
    news = lambda: "at=" + read("/proc/uptime").split()[0]
    def network(n):                             # the page asks for the Wi-Fi's name when this changes
        write(T + "/root/proc/net/route", "wlan0 %d\n" % n)
    network(1); p, q = start("remote"); a, u = asked(), used(q); time.sleep(7)
    seen = used(q) - u
    print("     Remote, in front: %.2f ms in 7 s" % seen)
    network(2); ok("Remote in front looks for news", wait(lambda: asked() > a, 2.5))
    w = cover(); time.sleep(1.5); a = asked(); network(3); time.sleep(7); ok("covered, it asks nothing", asked() == a)
    write(state, news() + "\nstate=off\npid=1\nreason=Wi-Fi was lost.\nhint=\nclock=12:00\n"); time.sleep(1.5)
    ok("news is not shown while it is covered", not shows("Wi-Fi was lost"))
    gone(w); ok("it is there as soon as the page is seen", wait(lambda: shows("Wi-Fi was lost"), 1.5))
    time.sleep(6); a = asked(); network(4); ok("and it looks for news again", wait(lambda: asked() > a, 2.5))
    lock(True); time.sleep(1.5); a = asked(); network(5); time.sleep(7); ok("locked, without a window over it: it asks nothing", asked() == a)
    write(state, news() + "\nstate=off\npid=1\nreason=The Wi-Fi address changed.\nhint=\nclock=12:01\n")
    lock(False); ok("unlocked: it catches up", wait(lambda: shows("address changed"), 2))
    lock(True); time.sleep(1.5); write(state, news() + "\nstate=off\npid=1\nreason=Something else.\nhint=\nclock=12:02\n"); time.sleep(1.5)
    ks.tap(700, 1000); ok("the event after unlocking is lost: a touch wakes it too", wait(lambda: shows("Something else"), 2))
    watchers = lambda: [n for n in processes("powerd") if "remote.lua" not in read("/proc/%d/cmdline" % n)]
    ok("one small program waits for the lock", len([n for n in watchers() if "tail" in read("/proc/%d/cmdline" % n)]) == 1)
    os.kill(q, signal.SIGKILL); ok("it goes with the page, also after a kill", wait(lambda: not watchers(), 3)); p.wait(5)


def part_remote_stays():
    write(IK + "/connect.sh", '''#!/bin/sh
case "$1" in wifi) echo Test network ;;
on) printf 'at=%%s\\nstate=on\\npid=%%s\\naddress=192.0.2.1\\nwifi=Test network\\nlaptops=0\\nends=\\nminutes=30\\nlink=wifi\\n' "$(cut -d" " -f1 /proc/uptime)" $$ > "%s/inktop-remote.state"; sleep 75; : ;; esac
''' % TMP)
    on = lambda: subprocess.run(["pgrep", "-xf", "sleep 75"], capture_output=True, text=True).stdout.split()
    for how in ("its window is destroyed", "it is opened again", "its home is gone"):
        if os.path.exists(TMP + "/inktop-remote.state"):
            os.remove(TMP + "/inktop-remote.state")
        h, by = home()
        p, q = start("remote", INKTOP_OPENED_BY=by)
        press("Turn on", 0.7); wait(lambda: shows("Remote is on"), 4)
        before, w = on(), None
        if how.startswith("its window"):
            gone(windows()[0])
        elif how.startswith("it is"):
            p2, q2 = start("remote")
        else:
            quit_home(h); w = cover()
        ok("Remote's page ends because %s: the connection stays" % how, wait(lambda: q not in alive("remote"), 6) and len(before) == 1 and on() == before)
        if how.startswith("it is"):
            ok("and the new page shows that it is on", wait(lambda: shows("Remote is on"), 3)); end(p2, "remote")
        for n in on():
            os.kill(int(n), signal.SIGKILL)
        if w:
            gone(w)
        if h.poll() is None:
            quit_home(h)
        end(p, "remote")


def half(fn, pages):
    def part():
        global HALF
        HALF = pages
        fn()
    return part


parts = {"same": part_same, "real_home": part_real_home, "locked": part_locked, "rest": part_rest, "remote_stays": part_remote_stays, "popup": part_popup}
for name, fn in (("destroyed", part_destroyed), ("twice", part_twice), ("home", part_home), ("front", part_front), ("hidden", part_hidden), ("time", part_time)):
    parts[name + "1"], parts[name + "2"] = half(fn, PAGES[:4]), half(fn, PAGES[4:])
if __name__ == "__main__":
    fk.logs.append(errors)
    run_parts(parts, 6)                         # more at once would disturb the other tests, see run-all.sh
