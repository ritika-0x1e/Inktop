"""A folder that looks like a Kindle to Inktop's scripts, with stand-ins for Amazon's commands, and a nested screen for its windows.

Shared by the tests of the home, Files, the browser and the rest. It checks our own logic; a real Kindle can still behave differently.
"""
import atexit, ctypes as c, os, shutil, signal, subprocess, sys, tempfile, time
import kindle_screen as ks
from kindle_screen import BAR, X

LUA = os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT to a luajit program")
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
T = os.path.realpath(tempfile.mkdtemp())
US, IK, TMP = T + "/us", T + "/us/inktop", T + "/tmp"
AMAZON, BROWSER = "com.lab126.KPPMainApp", "com.lab126.browser"
LAUNCHER = "tech.hackerdude.shell_integration.launcher"
PICTURES = None                                 # a folder for screenshots, or None
ONLY = None                                     # install just this part
PART_SECONDS = 240                              # the longest part takes about 90
failed = []
logs = []                                       # shown when a check fails


def write(path, text="", mode=0o644):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(text if isinstance(text, bytes) else text.encode())
    os.chmod(path, mode)


def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read()
    except OSError:
        return ""


ks.turned = lambda: "INV" in read(T + "/prop.epdcMode")


def ok(what, good):
    print(("ok   " if good else "FAIL ") + what, flush=True)
    if not good:
        failed.append(what)
        for log in logs:
            print("     -- " + os.path.basename(log) + "\n     " + "\n     ".join(read(log).splitlines()[-25:]), flush=True)


def wait(test, seconds=5):
    end = time.time() + seconds
    while time.time() < end:
        if test():
            return True
        time.sleep(0.04)
    return bool(test())


def stub(name, body):
    write(T + "/bin/" + name, "#!/bin/sh\n" + body + "\n", 0o755)


def event(service, line):                       # what lipc-wait-event would print
    with open(T + "/ev." + service, "a") as f:
        f.write(line + "\n")


def app(name, tell=True):
    write(T + "/prop.activeApp", name)
    if tell:
        event("appmgrd", 'appActivating 0 "%s"' % name)
        event("appmgrd", 'appActivating 1 "%s"' % name)


def cover():                                    # another program's window, black, over the whole page
    w = X.XCreateSimpleWindow(ks.d, ks.root, 0, BAR, 1072, 1448 - BAR, 0, 0, 0)
    X.XMapRaised(ks.d, w)
    X.XSync(ks.d, 0)
    return w


def gone(w):
    X.XDestroyWindow(ks.d, w)
    X.XSync(ks.d, 0)


def picture(name):
    im = ks.look()
    if PICTURES:
        im.save(PICTURES + "/" + name + ".png")
    return im


def processes(what=""):
    found = []
    for p in filter(str.isdigit, os.listdir("/proc")):
        line = read("/proc/%s/cmdline" % p).replace("\0", " ")
        if T in line and what in line and int(p) != os.getpid():
            found.append(int(p))
    return found


def trace():
    return [l.split("\t") for l in read(T + "/trace").splitlines()]


def popup_trace():
    return [l.split("\t") for l in read(T + "/trace.popup").splitlines()]


def shows(*words):
    text = read(T + "/trace")
    return all(w in text for w in words)


def where(label, lines=None, exact=False):      # a button, a row or a free part whose text starts with this
    for l in lines or trace():
        if l[0] in ("button", "tap", "free") and (l[1] == label if exact else l[1].startswith(label)):
            return int(float(l[2])), int(float(l[3]))
    raise LookupError("not on the page: " + label + "\n" + read(T + "/trace"))


def settled():                                  # new parts take no taps for half a second after the page changed, however late that was
    wait(lambda: os.path.exists(T + "/trace") and time.time() - os.stat(T + "/trace").st_mtime >= 0.6, 3)


def there(label, exact):
    try:
        return where(label, exact=exact)
    except LookupError:
        return None


def press(label, pause=0.0, exact=False):
    time.sleep(pause)
    wait(lambda: there(label, exact), 3)
    if pause >= 0.5:
        settled()
    x, y = where(label, exact=exact)
    ks.tap(x, y + BAR)


def press_popup(label, pause=1.1):              # a popup takes no taps in its first second. No window manager here, so it is in the corner
    time.sleep(pause)
    b = next(l for l in popup_trace() if l[0] == "button" and l[1] == label)
    ks.tap(int(float(b[2])), int(float(b[3])))


def hold(label, seconds=0.9):
    x, y = where(label)
    ks.hold(x, y + BAR, seconds)
    ks.finger(x, y + BAR, 0)


def lock(on, tell=True):                        # tell=False: the event is still on its way, but the Kindle is locked already
    write(T + "/prop.state", "screenSaver\n" if on else "active\n")
    if tell:
        event("powerd", "goingToScreenSaver 2" if on else "outOfScreenSaver 1")


def computer(has_drive, tell=True):             # a computer takes the drive, or gives it back
    write(T + "/root/proc/mounts", "" if has_drive else "/dev/loop/0 /mnt/base-us vfat rw 0 0\n")
    if tell:
        event("volumd", "driveModeStateChanged %d" % has_drive)


def koreader(on):                               # it pauses the window manager, here a sleeping stand-in
    manager.send_signal(signal.SIGSTOP if on else signal.SIGCONT)


def serve(answer, name):                        # a small web server that our programs may reach as http://name. answer(path): status, kind, body. Returns the paths asked for
    import http.server, threading
    asked = []

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            asked.append(self.path)
            status, kind, body = answer(self.path)
            body = body if isinstance(body, bytes) else body.encode()
            try:
                self.send_response(status); self.send_header("Content-Type", kind); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
            except OSError:
                pass

        def log_message(self, *a):
            pass
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    os.environ["INKTOP_TEST_NET"] = "%s=127.0.0.1:%d" % (name, s.server_address[1])
    return asked


def install():                                  # all of Inktop, or only the files in the list of the part ONLY
    shutil.copytree(ROOT + "/kindle/inktop", IK)
    for name in sorted(os.listdir(ROOT + "/apps")):         # the owner's own apps, as laptop/install-app.sh does
        own = next((d for d in (ROOT + "/apps/" + name, ROOT + "/apps/" + name + "/kindle") if os.path.isfile(d + "/parts.txt")), None)
        if own:
            os.makedirs(IK + "/" + name)
            for f in read(own + "/parts.txt").split():
                if f.startswith("inktop/" + name + "/"):
                    os.makedirs(os.path.dirname(US + "/" + f), exist_ok=True)
                    shutil.copy(own + f[len("inktop/" + name):], US + "/" + f)
            shutil.copy(own + "/" + name + ".app", IK + "/apps/")
            shutil.copy(own + "/parts.txt", IK + "/parts/" + name + ".txt")
    if ONLY:
        keep = read(IK + "/parts/" + ONLY + ".txt").split("\n") + ["inktop/connect.sh"] + ["inktop/ui/" + f for f in os.listdir(IK + "/ui")]     # and Remote
        for folder, _, names in os.walk(IK):
            for f in names:
                if os.path.relpath(folder + "/" + f, US) not in keep:
                    os.remove(folder + "/" + f)
    os.makedirs(IK + "/icons", exist_ok=True)
    for f in os.listdir(ROOT + "/docs/design/icons"):
        shutil.copy(ROOT + "/docs/design/icons/" + f, IK + "/icons/")
    for f in os.listdir(IK + "/apps"):          # the same app files, but this folder's programs
        write(IK + "/apps/" + f, read(IK + "/apps/" + f).replace("/mnt/us", US).replace("/var/local/kmc", T + "/kmc"))
    write(US + "/koreader/koreader.sh", '#!/bin/sh\necho "koreader $*" >> "%s/opened"\n' % T, 0o755)
    write(T + "/kmc/bin/kpm", '#!/bin/sh\necho "kpm $*" >> "%s/opened"\n' % T, 0o755)


def setup(parts=True):
    global manager, server
    for name in ("Xephyr", "setsid"):
        shutil.which(name) or sys.exit(name + " is missing")
    X.XMapRaised.argtypes = X.XDestroyWindow.argtypes = [c.c_void_p, c.c_ulong]
    os.makedirs(TMP); os.makedirs(US + "/documents"); os.makedirs(US + "/system")
    if parts:
        install()
    os.makedirs(US + "/koreader", exist_ok=True)
    shutil.copy(LUA, US + "/koreader/luajit")
    stub("lipc-wait-event", 'exec tail ---disable-inotify -n 0 -s 0.05 -f "%s/ev.${4#com.lab126.}"' % T)
    stub("lipc-get-prop", '[ "$1" = -s ] && shift; cat "%s/prop.$2" 2>/dev/null' % T)
    stub("lipc-set-prop", 'echo "$*" >> "%s/set"' % T)
    stub("iwgetid", "echo Test network")
    for s in ("appmgrd", "powerd", "volumd", "winmgr"):
        write(T + "/ev." + s)
    for name, value in {"activeApp": AMAZON, "cmState": "CONNECTED", "state": "active", "epdcMode": "Y8", "battLevel": "87", "isCharging": "0"}.items():
        write(T + "/prop." + name, value + "\n")
    write(T + "/root/proc/device-tree/compatible", "amzn,imx6sll-rex\0fsl\0")
    write(T + "/root/proc/meminfo", "MemTotal: 502000 kB\nMemFree: 60000 kB\nMemAvailable: 215040 kB\n")
    write(T + "/root/etc/prettyversion.txt", "Kindle 5.15.1.1 (1 2)\n")
    write(T + "/root/proc/mounts", "/dev/loop/0 /mnt/base-us vfat rw 0 0\n")
    manager = subprocess.Popen(["sleep", "600"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    stub("pidof", "echo %d" % manager.pid)
    server = ks.open_screen()                   # before DISPLAY changes
    os.environ.update(PATH=T + "/bin:" + os.environ["PATH"], DISPLAY=ks.SCREEN, INKTOP_HOME=IK, INKTOP_US=US, INKTOP_KOREADER=US + "/koreader",
                      INKTOP_TMP=TMP, INKTOP_ROOT=T + "/root", INKTOP_UI_TRACE=HERE + "/ui-trace.lua", INKTOP_UI_TRACE_TO=T + "/trace")
    atexit.register(clean)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))


def clean():
    for p in processes():
        try:
            os.kill(p, signal.SIGKILL)
        except OSError:
            pass
    manager.kill(); server.terminate()
    shutil.rmtree(T, ignore_errors=True)


def run_parts(parts, most=99):
    """Runs the named part, or all of them side by side but at most so many at once, each on a screen of its own. A folder as an argument gets the pictures."""
    global PICTURES
    names = [a for a in sys.argv[1:] if a in parts]
    folders = [a for a in sys.argv[1:] if a not in parts]
    if folders:
        os.path.isdir(folders[0]) or sys.exit("No part or folder named " + folders[0])
        PICTURES = os.path.abspath(folders[0])
    if len(names) == 1:
        setup()
        parts[names[0]]()
        sys.exit(bool(failed))
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))
    names, jobs, bad = names or list(parts), [], False
    try:
        for at in range(0, len(names), most):
            jobs = [(n, subprocess.Popen([sys.executable, sys.argv[0], n] + folders, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True)) for n in names[at:at + most]]
            bad = _collect(jobs) or bad
    finally:                                    # stopped from outside: the parts are in groups of their own
        for _, j in jobs:
            if j.poll() is None:
                os.killpg(j.pid, signal.SIGTERM)
        shutil.rmtree(T, ignore_errors=True)
    sys.exit(bad)


def _collect(jobs):
    bad = False
    end = time.time() + PART_SECONDS
    for n, j in jobs:
        try:
            out = j.communicate(timeout=max(1, end - time.time()))[0]
        except subprocess.TimeoutExpired:
            os.killpg(j.pid, signal.SIGTERM)    # it still tidies up, see setup
            try:
                out = j.communicate(timeout=10)[0]
            except subprocess.TimeoutExpired:
                os.killpg(j.pid, signal.SIGKILL)
                out = j.communicate()[0]
            out += "FAIL %s took longer than %d seconds and was stopped\n" % (n, PART_SECONDS)
        print("-- " + n + "\n" + out, end="", flush=True)
        if j.returncode:
            bad = True
            print("part %s failed" % n)
    return bad
