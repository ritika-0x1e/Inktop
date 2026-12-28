#!/usr/bin/env python3
"""Tests the Home button on every page of ours: its place, its look, what one tap does, when it asks and when it is away. It does not test a real Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-home-button.py [part] [folder for pictures]
"""
import importlib.util, json, os, shutil, subprocess, time
from PIL import Image
import fake_kindle as fk, kindle_screen as ks, pictures as pic
from fake_kindle import *
spec = importlib.util.spec_from_file_location("test_files", HERE + "/test-files.py")
tf = importlib.util.module_from_spec(spec); spec.loader.exec_module(tf)

LOG = TMP + "/inktop-home.log"
logs += [LOG, TMP + "/inktop-ui.log"] + [TMP + "/inktop-%s.log" % n for n in ("files", "gallery", "browser", "system", "saved", "dashboard")]
PLACE = "934 0 100 90"                          # x, y, width and height of its tap area, on every page
P = US + "/Pictures"
there = lambda: [l[1] for l in trace() if l[0] == "home"] == [PLACE]
away = lambda: not shows("Home button")
flashes = lambda: read(T + "/flashes").splitlines()
ours = lambda: [p for p in processes() if any(w in read("/proc/%d/cmdline" % p) for w in ("inktop-app-", "app.sh", "inktop-ui/"))]
mode, checked = "light", []


def dark(on):
    global mode
    mode = "dark" if on else "light"
    write(T + "/prop.epdcMode", "Y8INV\n" if on else "Y8\n")


def ink():                                      # the house as the eye sees it: its outline inside the tap area, black on white, or white on black in dark mode
    im = ks.look().crop((952, BAR + 14, 1016, BAR + 86))
    if mode == "dark": im = im.point(lambda v: 255 - v)
    return im.point(lambda v: 255 if v < 128 else 0).getbbox(), sum(v < 128 for v in im.getdata()), im.getpixel((1, 1)), im.getpixel((32, 50))


def page(name):                                 # one page: the button is where it has to be, looks as it has to, and touches nothing
    time.sleep(0.35)
    good, seen, hit = wait(there, 2), ink(), [l[1] for l in trace() if l[0] == "overlap"]
    checked.append(seen)
    ok("%s, %s: the button is there: %s %s" % (name, mode, seen, hit), good and not hit and seen == checked[0] and seen[2] == 255 and seen[1] > 300)


def go(label, shown, name=None):                # tap, wait for these words, look at the page
    press(label, 0.7); ok("  " + label + " leads to " + shown, wait(lambda: shows(shown), 9))
    if name: page(name)


def content():
    pic.wallpapers(); pic.folder(); shutil.copy(P + "/sea.jpg", IK + "/wallpapers/sea.jpg")
    for n in ("black.png", "white.png", "busy.png"): os.remove(IK + "/wallpapers/" + n)
    write(IK + "/settings.conf", "wallpaper=sea.jpg\nlatitude=52.5\nlongitude=13.4\nplace=Berlin, Germany\n")


def home(what="open"):
    if what == "open":
        for f in ("/trace", "/trace.drawn"): os.path.exists(T + f) and os.remove(T + f)
    subprocess.run(["sh", IK + "/home/home.sh", what], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)


def begin():                                    # our home is open and has done its first full refresh
    conf = read(IK + "/device.conf"); write(IK + "/device.conf", conf.replace("FULL_REFRESH=driver ", "FULL_REFRESH=eips "))
    stub("eips", 'echo "$(wc -l < "%s/trace.drawn")" >> "%s/flashes"' % (T, T))
    home(); wait(lambda: os.path.exists(T + "/trace.drawn"), 8); ks.shrink(); time.sleep(0.5); app(AMAZON)
    ok("the home is open", wait(flashes, 6)); time.sleep(0.5)
    ok("there is no Home button on it", shows(".app") and away())


def tile(name, shown):
    write(T + "/trace.drawn"); press(name + ".app", 0.7)
    ok(name + " opens", wait(lambda: shows(shown), 8)); ks.shrink(); time.sleep(0.8)


def kept():                                     # what is in /tmp beside the home's own things
    return sorted(os.path.relpath(d + "/" + f, TMP) for d, _, names in os.walk(TMP) for f in names if not os.path.relpath(d + "/" + f, TMP).startswith(("inktop-home", "inktop-wallpaper", "inktop-weather")))


def works(files):                               # the files that a page has made for itself. Its program, its log, the Gallery's list and what was copied stay, as after Close
    return [f for f in files if not f.startswith("inktop-ui/") and "/icons/" not in f and "/fonts/" not in f and not f.endswith((".lua", ".sh", ".conf", "/luajit", ".log")) and f not in ("inktop-gallery.list", "inktop-copied", "inktop-remote.state")]


def gone_home(what, before=None):               # one tap on it, and our home is there
    n, m = len(flashes()), len(read(LOG)); settled()
    if before is None: before = len(flashes())
    press("Home button"); home_there(what, n, m)


def home_there(what, n, m, one=True):
    ok(what + ": the program has ended, and nothing of it runs", wait(lambda: not ours(), 6))
    ok("  our home shows", wait(lambda: shows(".app", "clock ") and "in front" in read(LOG)[m:], 6))
    wait(lambda: len(flashes()) > n, 8); time.sleep(2.5)
    ok("  with one full refresh: %d" % (len(flashes()) - n), len(flashes()) == n + 1)
    ok("  no temporary files are left: %s" % works(kept()), not works(kept()))


def closed(name, shown):                        # Close from the first page does the same
    tile(name, shown); n, m = len(flashes()), len(read(LOG)); press("Close", 0.7); home_there("Close in " + name, n, m)


def both(fn):
    def part():
        content(); begin()
        for on in (False, True):
            if on:
                dark(True); event("winmgr", "nightModeStateChanged"); time.sleep(1.5); settled()
            fn()
    return part


def gallery():
    if mode == "light": closed("gallery", "photo|")
    tile("gallery", "photo|"); time.sleep(1.5); page("the Gallery"); picture("gallery-" + mode)
    ok("No wallpaper ends before it", next(float(l[2]) + 135 for l in trace() if l[1] == "No wallpaper") <= 934 - 16)
    go("No wallpaper", "The home gets", "a question"); go("Cancel", "photo|"); go("Menu", "Folders in", "the folders of the Gallery"); go("Back", "photo|")
    go("Find wallpapers", "key done", "Find wallpapers"); go("key cancel", "photo|")
    go("photo|" + P + "/lake.jpg", "picture ", "an opened picture"); picture("photo-" + mode)
    go("Next", "Loading"); wait(lambda: shows("picture "), 6); page("the next picture")
    go("Menu", "row|Rotate", "a picture's menu"); go("row|Details", "pixels", "details"); go("Back", "row|Rename"); go("row|Rename", "key done", "a new name"); go("key cancel", "row|Move"); go("row|Move", "Choose a folder", "choosing a folder"); go("row|" + P, "Move here", "a folder to move to"); go("Cancel", "row|Rotate")
    go("row|Rotate", "turned 0", "Rotate"); go("Turn right", "turned 1", "a turned picture"); gone_home("the Gallery, from Rotate")


def files():
    b = US + "/books"
    if mode == "light": closed("files", "row|")
    tile("files", "row|"); page("Files"); picture("files-" + mode); ok("Menu ends before it", next(float(l[2]) + 95 for l in trace() if l[1] == "Menu") <= 934 - 16)
    go("Menu", "row|", "the folder's menu"); go("Back", "row|"); go("New", "key done", "a new folder's name"); go("key cancel", "row|" + b); go("row|" + b, "head books", "a folder"); go("Select", "Cancel", "selecting"); go("Cancel", "Select")
    x, y = where("row|" + b + "/A long"); settled(); ks.hold(x, y + BAR); ks.finger(x, y + BAR, 0); wait(lambda: shows("row|Rename"), 3); page("the menu of a file with a long name"); go("row|Rename", "key done", "a name to change"); go("key cancel", "notes.txt"); go("row|" + b + "/notes.txt", "paper", "a text"); go("Back", "cover.png")
    go("row|" + b + "/cover.png", "picture ", "an opened picture"); picture("files-picture-" + mode); gone_home("Files, from an opened picture")


def browser():
    if mode == "light": closed("browser", "Bookmarks")
    tile("browser", "Bookmarks"); page("Browser"); go("row|http://site.test/paper", "img 1.", "a web page"); time.sleep(1.5); picture("browser-" + mode)
    ok("the page's menu ends before it", next(float(l[2]) + 44 for l in trace() if l[1] == "top menu") <= 934 - 16)
    go("top menu", "row|Copy", "a web page's menu"); go("Back", "Page 1"); go("address ", "key done", "another address"); go("key cancel", "Page 1"); go("Next", "Page 2", "the second screen"); gone_home("Browser, from the second screen")


def system():
    if mode == "light": closed("system", "Battery")
    tile("system", "Battery"); page("System"); picture("system-" + mode); go("row|Clock", "clock|", "the clocks"); go("Back", "row|Weather"); go("row|Weather", "Change", "the weather's place"); go("Change", "key done", "a new place"); go("key cancel", "Clear"); go("Back", "row|Reset")
    go("row|Reset", "first place", "Reset screen layout"); go("Cancel", "Next"); go("Next", "row|About"); go("row|About", "Largest", "About Inktop"); gone_home("System, from About Inktop")
    tile("system", "Battery"); go("row|Dashboard", "Preview."); wait(lambda: shows("dashboard "), 9); ks.shrink(); time.sleep(0.8); page("the dashboard's preview")
    ok("System is still below it", len([p for p in ours() if "system.lua" in read("/proc/%d/cmdline" % p)]) == 1); gone_home("the dashboard, over System")
    tile("system", "Battery"); go("row|Commands", "A tap runs it"); ks.shrink(); time.sleep(0.8); page("Commands"); go("row|" + IK + "/commands/say.sh", "all is well", "what a command said"); gone_home("Commands, over System")


def part_system():
    write(IK + "/commands/say.sh", "#!/bin/sh\n# Name: Say\necho all is well\n"); both(system)()


def part_browser():
    import io
    b = io.BytesIO(); pic.scene(3, (900, 500)).save(b, "JPEG")
    fk.serve(lambda path: (200, "image/jpeg", b.getvalue()) if path == "/p.jpg" else (200, "text/html", pic.ARTICLE), "site.test")
    write(IK + "/links.txt", "http://site.test/paper\tThe history of paper\n"); both(browser)()


STATE = TMP + "/inktop-remote.state"


def remote():
    if os.path.exists(STATE): os.remove(STATE)
    tile("remote", "Remote is off"); page("Remote, off"); go("Allowed laptops", "None yet", "Allowed laptops"); go("Back", "Remote is off"); press("Turn on", 0.7); ok("it turns on", wait(lambda: shows("Remote is on"), 4)); page("Remote, on"); picture("remote-" + mode)
    on = lambda: subprocess.run(["pgrep", "-xf", "sleep 77"], capture_output=True, text=True).stdout.split(); before = on()
    n, m = len(flashes()), len(read(LOG)); go("Allowed laptops", "None yet"); settled(); press("Home button"); ok("Remote's page ends", wait(lambda: not [p for p in ours() if "remote.lua" in read("/proc/%d/cmdline" % p)], 5))
    wait(lambda: len(flashes()) > n, 6); time.sleep(2.5); ok("our home shows, with one full refresh: %d" % (len(flashes()) - n), len(flashes()) == n + 1 and shows("clock ")); ok("Remote is still on", len(before) == 1 and on() == before and "state=on" in read(STATE)); [os.kill(int(p), 9) for p in on()]


def part_remote():
    write(IK + "/connect.sh", '''#!/bin/sh
case "$1" in wifi) echo Test network ;;
on) printf 'at=%%s\\nstate=on\\npid=%%s\\naddress=192.0.2.1\\nwifi=Test network\\nlaptops=0\\nends=\\nminutes=30\\nlink=wifi\\n' "$(cut -d" " -f1 /proc/uptime)" $$ > "%s"; sleep 77; : ;; esac
''' % STATE)
    both(remote)()


def direct(what, shown, *words):                # a page that was opened from the library, not from our home
    os.path.exists(T + "/trace") and os.remove(T + "/trace")
    p = subprocess.Popen(["sh", IK + "/" + what] + list(words), stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL); wait(lambda: shows(shown), 8); ks.shrink(); time.sleep(0.8); return p


def part_library():
    content(); write(IK + "/connect.sh", "#!/bin/sh\necho Test network\n"); p = direct("ui/open.sh", "Remote is off", "remote"); page("Remote's page without our home"); press("Home button", 0.7); p.wait(5)
    ok("our home is not open yet: it opens", wait(lambda: "home opens" in read(LOG), 8)); ks.shrink(); time.sleep(0.4); app(AMAZON); ok("and shows", wait(lambda: "in front to stay" in read(LOG), 6)); home("off")

    begin(); press("kindle-home.app", 0.7); time.sleep(1.2); w = cover(); time.sleep(0.5); n, m = len(flashes()), len(read(LOG))
    p = direct("ui/open.sh", "Remote is off", "remote"); press("Home button", 0.7); p.wait(5); time.sleep(0.4); app(LAUNCHER); time.sleep(0.2); app(AMAZON)
    ok("Amazon's home was in front, and Remote was tapped in the library: ours shows", wait(lambda: "in front to stay" in read(LOG)[m:], 9)); time.sleep(2.5); ok("with one full refresh: %d" % (len(flashes()) - n), len(flashes()) == n + 1); gone(w)

    time.sleep(5); tile("files", "row|"); w = cover(); X.XLowerWindow(ks.d, w); X.XSync(ks.d, 0)          # something else has come between our home and the page
    [X.XRaiseWindow(ks.d, k) for k in pages_open()[:1]]; X.XSync(ks.d, 0); time.sleep(0.6); home_window = pages_open()[-1]; X.XLowerWindow(ks.d, home_window); X.XSync(ks.d, 0); time.sleep(0.4)
    n, m = len(flashes()), len(read(LOG)); press("Home button", 0.7); ok("another window lies between: our home comes to the front", wait(lambda: "in front to stay" in read(LOG)[m:], 9)); time.sleep(2.5); ok("  with one full refresh: %d" % (len(flashes()) - n), len(flashes()) == n + 1); gone(w); home("off")

    os.rename(IK + "/home", T + "/home-away"); p = direct("ui/open.sh", "Remote is off", "remote"); ok("our home is not installed: no button", away()); press("Close", 0.7); p.wait(5)


def pages_open():                               # the windows of our pages, the top one first
    r, q, kids, n = c.c_ulong(), c.c_ulong(), c.POINTER(c.c_ulong)(), c.c_uint(); found = []
    X.XQueryTree(ks.d, ks.root, c.byref(r), c.byref(q), c.byref(kids), c.byref(n)); X.XFetchName.argtypes = [c.c_void_p, c.c_ulong, c.POINTER(c.c_char_p)]
    for k in reversed(kids[:n.value]):
        a, name = ks.Attributes(), c.c_char_p()
        if X.XGetWindowAttributes(ks.d, k, c.byref(a)) and a.mapped == 2 and X.XFetchName(ks.d, k, c.byref(name)) and b"org.inktop" in (name.value or b""): found.append(k)
    return found


def part_typed():
    content(); begin()
    for on in (False, True):
        dark(on); event("winmgr", "nightModeStateChanged"); time.sleep(1.2)
        tile("files", "row|"); go("New", "key done"); tf.typing("abc"); wait(lambda: shows("typed abc"), 2); settled(); before = len(ours())
        write(T + "/trace.popup"); press("Home button"); ok("%s: something is typed: it asks" % mode, wait(lambda: any("Stay" in l for l in popup_trace()), 3) and shows("typed abc")); time.sleep(0.4); picture("asks-" + mode)
        ok("the question has no Home button", "Home button" not in read(T + "/trace.popup")); press_popup("Stay"); time.sleep(0.6); ok("Stay: the page and the text are still there", shows("typed abc") and len(ours()) == before)
        tf.typing("d"); ok("and typing goes on", wait(lambda: shows("typed abcd"), 2)); settled(); write(T + "/trace.popup"); n, m = len(flashes()), len(read(LOG)); press("Home button"); wait(lambda: any("Leave" in l for l in popup_trace()), 3); press_popup("Leave")
        home_there("Leave", n, m); ok("nothing was made", not os.path.exists(US + "/abcd"))
    tile("files", "row|" + US + "/books"); go("row|" + US + "/books", "notes.txt"); x, y = where("row|" + US + "/books/notes.txt"); settled(); ks.hold(x, y + BAR); ks.finger(x, y + BAR, 0); wait(lambda: shows("row|Rename"), 3); go("row|Rename", "typed notes.txt"); gone_home("a name that was not changed: no question")
    if shows("browser.app"): tile("browser", "Bookmarks"); tf.typing("tea"); settled(); write(T + "/trace.popup"); press("Home button"); ok("words typed on Browser's first page: it asks", wait(lambda: any("Stay" in l for l in popup_trace()), 3))


def part_busy():
    content(); begin(); real = {n: shutil.which(n) for n in ("cp", "mv", "rm", "mkdir", "basename", "grep")}
    def slow(name): stub(name, 'sleep 2.5; exec %s "$@"' % real[name])
    def fast(name): os.remove(T + "/bin/" + name)
    def during(what, name, done, pages="files"):          # name: the program that is slow now
        good = wait(away, 1); start = time.time(); alive = ours(); time.sleep(0.15); ks.tap(984, BAR + 45); stayed = good
        while time.time() - start < 1.8: stayed = stayed and away(); time.sleep(0.05)
        im = ks.look().crop((934, BAR, 1034, BAR + 88)); empty = im.getextrema()[0] > 200 or shows("picture ")
        ok("%s: the button is away, also on the glass, and a tap there does nothing" % what, stayed and empty and ours() != [])
        ok("  it was done, and the button is back", wait(lambda: done() and there(), 9)); fast(name); time.sleep(0.3)
    exists = os.path.exists; b = US + "/books"
    tile("files", "row|" + b); go("row|" + b, "notes.txt")
    def menu(name): x, y = where("row|" + b + "/" + name); settled(); ks.hold(x, y + BAR); ks.finger(x, y + BAR, 0); wait(lambda: shows("row|Details"), 3)
    menu("notes.txt"); go("row|Copy", "Paste here"); slow("cp"); press("Paste here", 0.7); wait(lambda: shows("typed "), 2); press("key done", 0.7); during("copying", "cp", lambda: exists(b + "/notes 2.txt") or exists(b + "/notes (2).txt") or len([f for f in os.listdir(b) if f.startswith("notes")]) == 2)
    other = next(f for f in os.listdir(b) if f.startswith("notes") and f != "notes.txt")
    menu(other); slow("mv"); go("row|Rename", "key done"); tf.typing("x"); press("key done"); during("renaming", "mv", lambda: exists(b + "/" + other + "x"))
    menu(other + "x"); slow("rm"); go("row|Delete", "cannot be undone"); press("Delete", 0.7, exact=True); during("deleting", "rm", lambda: not exists(b + "/" + other + "x"))
    menu("list.dat"); slow("basename"); press("row|Zip", 0.7); during("zipping", "basename", lambda: exists(b + "/list.zip"))
    gone_home("Files, after all that")

    tile("gallery", "photo|"); go("photo|" + P + "/lake.jpg", "picture "); go("Menu", "row|Rotate"); go("row|Rotate", "turned 0"); go("Turn right", "turned 1"); slow("cp"); press("Save copy", 0.7); during("saving a turned copy", "cp", lambda: exists(P + "/lake rotated.jpg"))
    go("photo|" + P + "/hills.jpg", "picture "); go("Menu", "row|Set"); slow("cp"); press("row|Set", 0.7); during("setting the wallpaper", "cp", lambda: "wallpaper=hills.jpg" in read(IK + "/settings.conf"))
    go("photo|" + P + "/morning.jpg", "picture "); go("Menu", "row|Delete"); go("row|Delete", "recycle"); slow("rm"); press("Delete", 0.7, exact=True); during("deleting a picture", "rm", lambda: not exists(P + "/morning.jpg"))
    settled(); [press("Home button")]; time.sleep(0.5); ok("Home still works afterwards", wait(lambda: not ours(), 5))


parts = {"gallery": both(gallery), "files": both(files), "browser": part_browser, "system": part_system, "remote": part_remote, "library": part_library, "typed": part_typed, "busy": part_busy}
if __name__ == "__main__":
    X.XRaiseWindow.argtypes = X.XLowerWindow.argtypes = [c.c_void_p, c.c_ulong]
    run_parts(parts, 4)
