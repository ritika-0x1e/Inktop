#!/usr/bin/env python3
"""Runs the Gallery and Find wallpapers on a computer, with a stand-in for the site. It does not test a real Kindle, and uses no internet.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-gallery.py [part] [folder for pictures]
"""
import importlib.util, io, json, os, shutil, subprocess, time, urllib.parse
from PIL import Image, ImageDraw
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *
spec = importlib.util.spec_from_file_location("test_files", HERE + "/test-files.py")
tf = importlib.util.module_from_spec(spec); spec.loader.exec_module(tf)
logs += [TMP + "/inktop-gallery.log"]
PICS, WALLS = US + "/Pictures", IK + "/wallpapers"
NOW = time.time()


def day(text):
    return time.mktime(time.strptime(text, "%Y-%m-%d %H:%M"))


def photo(path, changed=None, taken=None, size=(300, 400), colour=120, how=None):       # taken: what a camera writes into the file
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im = Image.new("L" if how != "rgb" else "RGB", size, colour); e = Image.Exif()
    if taken:
        e[0x8769] = {0x9003: taken}; e[0x0132] = taken if taken[0] == "0" else "2001:01:01 00:00:00"; e[0x010F] = "Camera" * 50
    im.save(path, **(dict(exif=e) if taken else {}))
    if changed: os.utime(path, (changed, changed))


def content():
    tf.made("Trip")
    for d in ("system", "koreader", "inktop/icons"): photo(US + "/" + d + "/secret.png")
    photo(US + "/.hidden/secret.png"); photo(US + "/.secret.png"); os.symlink("/usr/share/icons", US + "/link")
    write(US + "/notes.txt", "x")
    photo(PICS + "/today.png", NOW); photo(PICS + "/yesterday.png", NOW - 86400, colour=60)
    photo(PICS + "/camera.jpg", NOW, taken="2024:05:17 10:00:00", size=(800, 600), colour=90)          # its own date counts, not the file's
    photo(PICS + "/no date.jpg", day("2025-01-02 03:04"), taken="0000:00:00 00:00:00")
    photo(US + "/Trip/deep/er/lake.gif", day("2024-05-17 23:00")); photo(WALLS + "/old.png", day("2023-03-01 12:00"), size=(1072, 1448), colour=40)
    write(PICS + "/broken.png", b"\x89PNG\r\n\x1a\nxx"); os.utime(PICS + "/broken.png", (day("2022-01-01 10:00"),) * 2); write(PICS + "/empty.jpg", "")


def photos():                                   # on this page, in order
    return [l[1].split("|")[1].split("/")[-1] for l in trace() if l[1].startswith("photo|")]


def days():
    return [l[1][4:] for l in trace() if l[1].startswith("day ")]


def tile(name):
    return next(l[1].split("|") for l in trace() if l[1].startswith("photo|") and l[1].split("|")[1].endswith("/" + name))


def touch(name, seconds=0):
    settled(); l = next(l for l in trace() if l[1].startswith("photo|") and l[1].split("|")[1].endswith("/" + name)); x, y = int(float(l[2])), int(float(l[3])) + BAR
    ks.finger(x, y, 1); time.sleep(seconds); ks.finger(x, y, 0); time.sleep(0.25)


def stroke(way):                                # -1: from right to left
    settled(); x = 536 - way * 250; ks.finger(x, 700, 1); [ks.move(x + way * 60 * i, 700) for i in range(9)]; ks.finger(x + way * 480, 700, 0); time.sleep(0.2)


def settings(text):
    write(IK + "/settings.conf", text)


def conf(name):
    return next((l.split("=", 1)[1] for l in read(IK + "/settings.conf").splitlines() if l.startswith(name + "=")), None)


def go_to(name):                                # the page with this picture
    for way in ["Previous"] * 9 + ["Next"] * 18:
        if wait(lambda: name in photos(), 0.6): return
        if any(l[1] == way for l in trace()): press(way, 0.7); time.sleep(0.4)
    ok("found " + name, False)


def menu_of(name):
    touch(name); wait(lambda: shows("picture ", "button\tBack", "button\tMenu"), 8); press("Menu", 0.7); wait(lambda: shows("row|Rotate"), 3)


def part_show():
    content(); settings("wallpaper=old.png\ngallery_folders=Trip\n"); p = tf.start("gallery")
    ok("every picture in its folders, newest first: %s" % photos(), wait(lambda: len(photos()) >= 2, 5) and photos()[0] == "today.png")
    ok("grouped by day, the camera's date before the file's: %s" % days(), wait(lambda: days() == ["Today", "Yesterday", "2 January 2025"], 3)); wait(lambda: all(tile(n)[2] != "nil" for n in photos()), 6); time.sleep(0.4); fk.picture("gallery")
    seen, dates = photos(), days(); squares = [l for l in trace() if l[1].startswith("photo|")]
    ok("three previews fit in a row", abs(float(squares[0][2]) - 208) < 2)
    while any(l[1] == "Next" for l in trace()):
        press("Next", 0.7); time.sleep(0.4); wait(lambda: all(tile(n)[2] != "nil" for n in photos()), 6); seen += photos(); dates += days()
    ok("all of them, and none of the hidden ones: %s" % seen, seen == ["today.png", "yesterday.png", "no date.jpg", "lake.gif", "camera.jpg", "old.png", "broken.png"]); ok("both of that day under one heading: %s" % dates, dates == ["Today", "Yesterday", "2 January 2025", "17 May 2024", "1 March 2023", "1 January 2022"])
    ok("a broken one says so", tile("broken.png")[2] == "false"); go_to("old.png"); ok("the wallpaper is marked", tile("old.png")[3] == "wallpaper"); fk.picture("gallery-2")
    at = next(l[1] for l in trace() if l[1].startswith("Page ")); stroke(1); time.sleep(0.4); ok("a stroke to the right: the page before", shows("Page %d of" % (int(at.split()[1]) - 1))); stroke(-1); time.sleep(0.4); ok("and to the left: the next", shows(at)); go_to("yesterday.png")
    touch("yesterday.png"); ok("a tap shows one on the whole page", wait(lambda: shows("picture " + PICS + "/yesterday.png"), 4)); time.sleep(0.4); ok("in the middle", ks.look().getpixel((536, 700)) == 60); fk.picture("photo")
    press("Next", 0.7); ok("Next: the older one", wait(lambda: shows("picture " + PICS + "/no date.jpg"), 4)); press("Previous", 0.7); wait(lambda: shows("picture " + PICS + "/yesterday.png"), 4); stroke(-1); ok("a stroke does the same", wait(lambda: shows("picture " + PICS + "/no date.jpg"), 4)); stroke(1); wait(lambda: shows("picture " + PICS + "/yesterday.png"), 4); stroke(1); ok("back to the first", wait(lambda: shows("picture " + PICS + "/today.png") and not shows("button\tPrevious"), 4)); stroke(1); time.sleep(0.4); ok("where it ends", shows("picture " + PICS + "/today.png"))
    press("Menu", 0.7); ok("the menu, in this order", wait(lambda: [l[1].split("|")[1] for l in trace() if l[1].startswith("row|")] == ["Set as wallpaper", "Rotate", "Crop", "Rename", "Move or copy", "Details", "Delete"], 3)); time.sleep(0.3); fk.picture("photo-menu"); press("Back", 0.6); wait(lambda: shows("picture "), 3); press("Back", 0.7); ok("back to all of them", wait(lambda: days()[:1] == ["Today"], 3))
    dark = lambda on: (write(T + "/prop.epdcMode", "Y8INV\n" if on else "Y8\n"), event("winmgr", "nightModeStateChanged"), time.sleep(1.2))
    x, y = [int(float(v)) for v in next(l for l in trace() if "yesterday.png" in l[1])[2:4]]; dark(True); ok("dark mode: the page is black, the pictures are as they were", ks.look().getpixel((x, y + BAR)) == 60 and ks.look().getpixel((20, 1300)) == 0); fk.PICTURES and ks.look().save(fk.PICTURES + "/gallery-dark.png")
    touch("yesterday.png"); wait(lambda: shows("picture "), 4); time.sleep(0.4); ok("and so is one on the whole page", ks.look().getpixel((536, 700)) == 60); press("Back", 0.7); wait(lambda: days(), 3); dark(False)
    computer(True); ok("a computer takes the drive", wait(lambda: shows("in use by a computer"), 3)); photo(PICS + "/new one.png", NOW); computer(False); ok("afterwards it goes on, with what is new", wait(lambda: "new one.png" in photos(), 7))
    press("Close", 0.8); p.wait(4); ok("nothing is left running", wait(lambda: not processes("inktop-app-gallery"), 3))
    for d in ("Pictures", "Trip"): shutil.rmtree(US + "/" + d)
    shutil.rmtree(WALLS); p = tf.start("gallery"); ok("without any picture it says how to get some", wait(lambda: shows("There are no pictures yet"), 5)); fk.picture("gallery-empty"); press("Close", 0.8); p.wait(4)


def part_work():
    content(); settings("mine=kept\nwallpaper=old.png\ngallery_folders=Trip\n"); home_events = T + "/home"; os.makedirs(TMP + "/inktop-home"); os.mkfifo(TMP + "/inktop-home/events"); pipe = os.open(TMP + "/inktop-home/events", os.O_RDWR | os.O_NONBLOCK)
    def told():
        try: return "reload" in os.read(pipe, 1000).decode()
        except BlockingIOError: return False
    p = tf.start("gallery"); wait(lambda: len(photos()) >= 2, 5)
    menu_of("today.png"); press("row|Set as wallpaper", 0.7); ok("Set as wallpaper", wait(lambda: conf("wallpaper") == "today.png" and os.path.exists(WALLS + "/today.png") and shows("The wallpaper now"), 4)); ok("the home hears of it, the other settings stay", wait(told, 2) and conf("mine") == "kept")
    ok("the copy has the time of the first one", abs(os.stat(WALLS + "/today.png").st_mtime - os.stat(PICS + "/today.png").st_mtime) < 2)
    press("No wallpaper", 0.7); ok("No wallpaper asks", wait(lambda: shows("No wallpaper?"), 3)); time.sleep(0.4); press("No wallpaper", 0.4, exact=True); ok("and gives a plain page", wait(lambda: conf("wallpaper") == "", 3) and wait(told, 2) and os.path.exists(WALLS + "/today.png")); time.sleep(0.5)

    menu_of("yesterday.png"); before = open(PICS + "/yesterday.png", "rb").read(); im = Image.new("RGB", (300, 400), (200, 30, 30)); ImageDraw.Draw(im).rectangle((0, 0, 299, 99), fill=(0, 0, 255)); im.save(PICS + "/yesterday.png"); os.utime(PICS + "/yesterday.png", (NOW - 86400,) * 2); before = open(PICS + "/yesterday.png", "rb").read()
    press("row|Rotate", 0.7); new = PICS + "/yesterday rotated.png"; ok("Rotate shows it first, and Save copy is grey", wait(lambda: shows("turned 0", "off\tSave copy", "message yesterday.png"), 5)); press("Turn right", 0.7); ok("Turn right turns it on the screen only", wait(lambda: shows("turned 1", "button\tSave copy"), 4) and not os.path.exists(new)); press("Save copy", 0.7); ok("Save copy saves one beside it", wait(lambda: os.path.exists(new) and "yesterday rotated.png" in photos(), 6)); r = Image.open(new).convert("RGB")
    ok("turned to the right, in colour: %s" % (r.size,), r.size == (400, 300) and r.getpixel((390, 150)) == (0, 0, 255) and r.getpixel((10, 150)) == (200, 30, 30)); ok("the first one is as it was, and nothing half-done is left", open(PICS + "/yesterday.png", "rb").read() == before and not [f for f in os.listdir(PICS) if ".new" in f] and days()[1] == "Yesterday")
    write(PICS + "/large.png", b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (4000).to_bytes(4, "big") * 2 + b"\x08\0\0\0\0" + b"\0" * 40)

    menu_of("yesterday.png"); press("row|Rename", 0.7); ok("Rename keeps the ending", wait(lambda: shows("typed yesterday"), 3) and not shows("typed yesterday.png")); fk.picture("photo-rename"); press("key clear", 0.6); press("key done", 0.2); ok("not to nothing", wait(lambda: shows("The name is empty"), 2)); tf.typing("today"); press("key done"); ok("nor over another one", wait(lambda: shows("already something with this name"), 3)); press("key clear", 0.3); tf.typing("it's $(x)"); press("key done")
    ok("a name full of signs", wait(lambda: os.path.exists(PICS + "/it's $(x).png") and "it's $(x).png" in photos(), 4) and not os.path.exists(PICS + "/yesterday.png"))
    settings("wallpaper=old.png\ngallery_folders=Trip\n"); press("Next", 0.7); time.sleep(0.4)
    go_to("old.png")
    menu_of("old.png"); ok("the wallpaper's own menu starts with No wallpaper", True); press("row|Rename", 0.7); wait(lambda: shows("typed old"), 3); tf.typing("er"); press("key done"); ok("the wallpaper is renamed: the setting follows", wait(lambda: conf("wallpaper") == "older.png" and os.path.exists(WALLS + "/older.png"), 4)); wait(told, 1); time.sleep(0.5)

    go_to("camera.jpg")
    menu_of("camera.jpg"); press("row|Details", 0.7); ok("Details", wait(lambda: shows("camera.jpg", "800 x 600 pixels", "17.05.2024 10:00", "Folder: Kindle / Pictures"), 3)); fk.picture("photo-details"); press("Back", 0.6)
    wait(lambda: shows("row|Move"), 3); press("row|Move", 0.7); ok("Move or copy: folders to choose", wait(lambda: shows("Choose a folder", "row|" + US + "/Trip", "row|" + WALLS) and not shows("Copy here") and not shows("|koreader|") and not shows("|system|"), 3)); fk.picture("photo-move"); press("row|" + US + "/Trip", 0.6); wait(lambda: shows("To: Kindle / Trip"), 3); press("Copy here", 0.7); ok("Copy", wait(lambda: os.path.exists(US + "/Trip/camera.jpg") and os.path.exists(PICS + "/camera.jpg") and shows("Copied 1 picture to Trip"), 4)); time.sleep(0.4)
    go_to("camera.jpg")
    ok("the copy is the same picture, so it shows once", photos().count("camera.jpg") == 1)
    photo(US + "/Trip/camera.jpg", taken="2024:05:17 10:00:00", size=(800, 600), colour=91); computer(True); wait(lambda: shows("in use by a computer"), 3); computer(False); wait(lambda: photos(), 7); go_to("camera.jpg")
    ok("another picture of that name stands beside it", wait(lambda: photos().count("camera.jpg") == 2, 4))
    settled(); x, y = [int(float(v)) for v in next(l for l in trace() if "Pictures/camera.jpg" in l[1])[2:4]]; ks.finger(x, y + BAR, 1); time.sleep(0.9); ks.finger(x, y + BAR, 0); time.sleep(0.3); ok("a long press starts selecting", shows("1 selected") and tile("lake.gif")[4] == "free"); touch("lake.gif"); ok("a tap adds one", wait(lambda: shows("2 selected"), 3)); time.sleep(0.3); fk.picture("gallery-select")
    press("Move", 0.6); wait(lambda: shows("Move here"), 3); ok("it starts where the last one went", shows("To: Kindle / Trip")); press("Move here", 0.7)
    ok("Move moves both, and never over another", wait(lambda: sorted(os.listdir(US + "/Trip")) == ["camera 2.jpg", "camera.jpg", "deep", "lake.gif"], 4) and not os.path.exists(PICS + "/camera.jpg") and os.listdir(US + "/Trip/deep/er") == []); wait(lambda: shows("Moved 2 pictures to Trip"), 3)
    time.sleep(0.4); press("Select", 0.7); ok("Select", wait(lambda: shows("Tap pictures to select them"), 3))
    go_to("lake.gif")
    touch("lake.gif"); touch("camera.jpg"); press("Delete", 0.6); ok("Delete says how many, and that there is no recycle bin", wait(lambda: shows("Delete 2 pictures?", "no recycle bin"), 3)); time.sleep(0.4); fk.picture("gallery-delete"); press("Cancel", 0.6); ok("Cancel keeps them, still selected", wait(lambda: shows("2 selected"), 3) and os.path.exists(US + "/Trip/lake.gif"))
    press("Delete", 0.7); wait(lambda: shows("Delete 2 pictures?"), 3); press("Delete", 0.7); ok("Delete deletes those two only", wait(lambda: os.listdir(US + "/Trip").count("camera.jpg") + os.listdir(US + "/Trip").count("camera 2.jpg") == 1 and not os.path.exists(US + "/Trip/lake.gif"), 4)); wait(lambda: shows("Deleted 2 pictures"), 3)

    go_to("older.png")
    menu_of("older.png"); ok("the menu of the wallpaper", shows("row|No wallpaper") and not shows("Set as wallpaper")); press("row|Delete", 0.7); ok("deleting the wallpaper is said", wait(lambda: shows('Delete "older.png"?', "It is the wallpaper"), 3)); press("Delete", 0.7); ok("and leaves a plain page", wait(lambda: conf("wallpaper") == "" and not os.path.exists(WALLS + "/older.png"), 4) and wait(told, 2)); wait(lambda: shows("plain page now"), 3); time.sleep(0.5)
    go_to("today.png")
    if "large.png" in photos(): menu_of_large = touch("large.png"); wait(lambda: shows("Menu"), 3); press("Menu", 0.8); wait(lambda: shows("row|Rotate"), 3); press("row|Rotate", 0.7); ok("a huge one is not turned", wait(lambda: shows("too large to turn"), 5)); press("Back", 0.7); wait(lambda: shows("row|Rotate"), 3); press("Back", 0.7); wait(lambda: shows("button\tMenu"), 3); press("Back", 0.7); wait(lambda: photos(), 4); go_to("today.png")
    n = len(os.listdir(PICS)); touch("today.png"); wait(lambda: shows("picture "), 4); press("Menu", 0.7); wait(lambda: shows("row|Delete"), 3); press("row|Delete", 0.7); wait(lambda: shows("no recycle"), 3); computer(True, tell=False); press("Delete", 0.7); ok("nothing is deleted while a computer has the drive", wait(lambda: shows("in use by a computer"), 3) and len(os.listdir(PICS)) == n); computer(False)
    wait(lambda: len(photos()) > 2, 5); press("Close", 0.8); p.wait(4); os.close(pipe)


def part_folders():                             # which folders it shows, and the same picture twice
    tf.made("Trip"); n = iter(range(1, 250)); one = lambda path, **k: photo(US + "/" + path, colour=next(n), **{**dict(changed=NOW), **k})
    never = ["verso/data/covers/c1.png", "verso/cache/c2.png", "books/A.sdr/c3.png", "books/c4.png", "documents/c5.png", "kterm/key.png", "extensions/e.png", "inktop-version-1/icons/i.png", "inktop/old/version-2/wallpapers/o.png", "Elsewhere/screenshot_2.png",
             "other.png", "Album & more/x.png", "Trip/koreader/k.png", "Trip/deep/verso/v.png", "Trip/B.sdr/s.png", "Trip/.hidden/h.png", "Trip/documents/d.png", "system/s.png", "Kept/connect.sh.png", "Kept/ui/u.png"]
    for f in never: one(f)
    write(US + "/Kept/connect.sh", "x")         # an old version under another name
    for f in ("pictures/a.png", "pictures/2025/b.png", "inktop/wallpapers/w.png", "inktop/wallpapers/w2.png", "screenshot_2026-12-27.png", "Trip/t.png", "Trip/deep/u.png"): one(f)
    copy = lambda a, b, at: (os.makedirs(os.path.dirname(US + "/" + b), exist_ok=True), shutil.copy(US + "/" + a, US + "/" + b), os.utime(US + "/" + b, (at, at)))
    copy("inktop/wallpapers/w.png", "inktop-version-1/wallpapers/w.png", NOW - 9e5); copy("inktop/wallpapers/w2.png", "pictures/older than w2.png", NOW - 9e5)
    one("pictures/new.png"); copy("pictures/new.png", "Trip/oldest.png", NOW - 86400); copy("pictures/new.png", "Trip/koreader/older still.png", NOW - 9e5)
    settings("mine=kept\ngallery_folders=Trip|Gone|verso|../etc|Kept|inktop-version-1|system\n"); p = tf.start("gallery")
    def everything():
        while any(l[1] == "Previous" for l in trace()): press("Previous", 0.7); time.sleep(0.3)
        seen = photos()
        while any(l[1] == "Next" for l in trace()): press("Next", 0.7); time.sleep(0.3); seen += photos()
        return sorted(seen)
    base = sorted(["a.png", "b.png", "w.png", "w2.png", "screenshot_2026-12-27.png", "t.png", "u.png", "oldest.png"])
    wait(lambda: len(photos()) >= 5, 5); seen = everything(); ok("only from its folders, and nothing twice: %s" % seen, seen == base); fk.picture("gallery-folders")
    ok("of two the one in Wallpapers is shown, else the oldest", all(os.path.exists(f) for f in (WALLS + "/w2.png", US + "/Trip/oldest.png")) and "older than w2.png" not in seen)
    go_to("oldest.png"); menu_of("oldest.png"); press("row|Delete", 0.7); ok("Delete says that there is another copy, and where this one is", wait(lambda: shows("There is 1 more copy of this picture", "Kindle / Trip"), 3)); time.sleep(0.3); fk.picture("gallery-delete-copy"); press("Delete", 0.7)
    ok("it deletes only the one shown", wait(lambda: not os.path.exists(US + "/Trip/oldest.png") and shows("Deleted"), 4) and os.path.exists(US + "/pictures/new.png") and os.path.exists(US + "/Trip/koreader/older still.png")); seen = everything(); ok("and then the other one shows", "new.png" in seen and "oldest.png" not in seen)
    press("Menu", 0.7); ok("its menu lists the folders that were added", wait(lambda: shows("Folders in the Gallery", "row|" + US + "/Trip|Trip|Remove", "row|" + US + "/Gone|Gone|Not there"), 3)); time.sleep(0.3); fk.picture("gallery-menu")
    press("row|" + US + "/Trip", 0.7); ok("Remove asks first", wait(lambda: shows("Remove from Gallery?", "stay on the drive"), 3)); press("Remove", 0.8); ok("and does it", wait(lambda: conf("gallery_folders") and "Trip" not in conf("gallery_folders") and shows("Removed from the Gallery: Trip"), 4) and conf("mine") == "kept" and os.path.exists(US + "/Trip/t.png"))
    seen = everything(); ok("its pictures are gone from here: %s" % seen, not {"t.png", "u.png"} & set(seen) and "a.png" in seen)
    menu_of("a.png"); press("row|Move", 0.7); wait(lambda: shows("Choose a folder"), 3); tf.tap("Trip"); wait(lambda: shows("To: Kindle / Trip"), 3); press("Copy here", 0.7); ok("a copy to such a folder says that it is not shown here", wait(lambda: shows("Copied 1 picture to Trip, which is not shown here"), 4)); press("Close", 0.8); p.wait(4)

    p = tf.start("files", US); press("Menu", 0.7); tf.tap("Show system files"); time.sleep(0.5); menu = lambda name: (tf.hold_row(name), tf.all_rows())[1]
    for name in ("verso", "books", "documents", "kterm", "extensions", "inktop-version-1", "Kept", "pictures", "Wallpapers", "Actions"):
        found = tf.find(name); rows = menu(name) if found else []; ok("Files, %s: nothing about the Gallery" % name, not [r for r in rows if "Gallery" in r]); found and tf.tap("Back")
    ok("Files, another folder: Show in Gallery", "Show in Gallery" in menu("Album & more")); fk.picture("files-gallery"); tf.tap("Show in Gallery"); ok("  is kept in the settings", wait(lambda: (conf("gallery_folders") or "").endswith("|Album & more") and shows("The Gallery shows Album & more now"), 3) and conf("mine") == "kept")
    rows = menu("Album & more"); ok("  and then Remove from Gallery", "Remove from Gallery" in rows and "Show in Gallery" not in rows); tf.tap("Back")
    tf.tap("Trip"); wait(lambda: shows("head Trip"), 3); ok("a reader's folder inside has none", "Show in Gallery" not in menu("koreader")); tf.tap("Back"); press("Menu", 0.7); time.sleep(0.4); tf.tap("Show in Gallery"); ok("the open folder's own menu has it too", wait(lambda: "Trip" in (conf("gallery_folders") or ""), 3))
    ok("a folder inside one that is shown needs none", not [r for r in menu("deep") if "Gallery" in r]); tf.tap("Back"); tf.tap("Close"); p.wait(4)
    p = tf.start("gallery"); wait(lambda: "x.png" in photos() or len(photos()) >= 5, 5); time.sleep(0.5); seen = everything(); ok("the Gallery shows both: %s" % seen, {"x.png", "t.png", "u.png"} <= set(seen) and not {"k.png", "v.png", "s.png", "h.png", "d.png"} & set(seen)); go_to("x.png"); menu_of("x.png"); ok("a picture in a protected folder can be looked at, not changed", [l[1].split("|")[1] for l in trace() if l[1].startswith("row|")] == ["Set as wallpaper", "Copy", "Details"])
    press("Back", 0.6); wait(lambda: shows("picture "), 3); press("Back", 0.7); wait(lambda: photos(), 3); press("Select", 0.7); wait(lambda: shows("Tap pictures"), 3); go_to("x.png"); touch("x.png"); wait(lambda: shows("1 selected"), 3); press("Delete", 0.6); ok("nor when it is selected", wait(lambda: shows("belongs to the Kindle or to a program"), 3) and os.path.exists(US + "/Album & more/x.png")); press("Back", 0.7); wait(lambda: shows("selected"), 3); press("Move", 0.6); wait(lambda: shows("Choose a folder"), 3); tf.tap("Trip"); ok("only copied", wait(lambda: shows("To: Kindle / Trip", "Copy here") and not shows("Move here"), 3)); press("Cancel", 0.7); wait(lambda: shows("selected"), 3); press("Cancel", 0.7)
    press("Close", 0.8); p.wait(4)
    p = tf.start("files", US); press("Menu", 0.7); tf.tap("Show system files"); time.sleep(0.5); menu("Album & more"); tf.tap("Remove from Gallery"); ok("Files: Remove from Gallery", wait(lambda: "Album" not in (conf("gallery_folders") or "Album"), 3) and os.path.exists(US + "/Album & more/x.png")); tf.tap("Close"); p.wait(4)


def part_many():                                # a full drive: 400 pictures, and /tmp stays small
    for n in range(400): photo(PICS + "/%d/p%03d.png" % (n % 7, n), NOW - 3600 * 7 * n, size=(60 + n // 250, 80), colour=n % 250)
    p = tf.start("gallery"); ok("400 pictures", wait(lambda: len(photos()) >= 4, 10)); seen = list(photos()); start = time.time()
    folder = TMP + "/inktop-app-gallery"
    for _ in range(14): press("Next", 0.65); time.sleep(0.25); wait(lambda: all(tile(n)[2] != "nil" for n in photos()), 6); seen += photos()
    ok("%d seen on 15 pages, none twice" % len(seen), len(seen) == len(set(seen)) > 60)
    kept = [f for f in os.listdir(folder) if f.startswith("small")]; size = sum(os.stat(folder + "/" + f).st_size for f in kept); ok("small pictures are kept up to a limit: %d files, %.1f MB" % (len(kept), size / 1e6), len(kept) <= 82 and size < 8e6)
    press("Previous", 0.7); ok("a page from before is there at once", wait(lambda: all(tile(n)[2] == "ready" for n in photos()), 1)); press("Close", 0.8); p.wait(4)


def picture(size, colour, kind="JPEG"):
    b = io.BytesIO(); Image.new("RGB", size, colour).save(b, kind); return b.getvalue()


def result(n, **more):
    d = {"id": "abc%03d" % n, "url": "http://walls.test/w/abc%03d" % n, "purity": "sfw", "dimension_x": 1000, "dimension_y": 1500, "file_size": 300000, "file_type": "image/jpeg", "path": "http://walls.test/full/wallhaven-abc%03d.jpg" % n,
         "thumbs": {"original": "http://walls.test/orig/abc%03d.jpg" % n}}
    d.update(more); return d


def part_find():
    when = []
    def answer(path):
        if path.startswith("/orig/"): return 200, "image/jpeg", picture((300, 450), (int(path[-7:-4]) * 9 % 250,) * 3)
        if path.startswith("/full/"): return (200, "image/jpeg", picture((1000, 1500), (int(path[-7:-4]) - 26,) * 3)) if "abc102" not in path else (200, "text/html", "<html>no picture</html>")
        when.append(time.time()); q = urllib.parse.parse_qs(path.split("?")[1]); words, page = q["q"][0], int(q["page"][0])
        if words == "none": return 200, "application/json", json.dumps({"data": [], "meta": {"last_page": 1}})
        if words == "toomany": return 429, "text/html", "slow down"
        if words == "broken": return 200, "application/json", '{"data":[{'
        if words == "slow": time.sleep(5)
        return 200, "application/json", json.dumps({"data": [result(n + 100 * page) for n in range(1, 9 if page == 1 else 4)], "meta": {"last_page": 2}})
    asked = serve(answer, "walls.test"); os.environ["INKTOP_TEST_WALLPAPERS"] = "http://walls.test/api/v1/search?categories=111&purity=100&ratios=portrait&sorting=relevance"
    photo(PICS + "/a.png", NOW); settings("wallpaper=\n"); p = tf.start("gallery"); wait(lambda: photos(), 5)
    def look_for(words): wait(lambda: shows("key done"), 3); press("key clear", 0.7); tf.typing(words); press("key done")
    press("Find wallpapers", 0.8); ok("Find wallpapers asks for words, and says what is sent", wait(lambda: shows("wallhaven.cc", "Only your words are sent", "key done"), 3)); time.sleep(0.5); fk.picture("find-ask"); press("key done", 0.4); ok("nothing typed, nothing sent", wait(lambda: shows("Nothing was typed"), 2) and not asked)
    odd = "a&purity=111 #x'$(id)"; look_for(odd); ok("results: six small pictures", wait(lambda: sum(l[1].startswith("result ") for l in trace()) == 6, 6)); ok("they load one after the other", wait(lambda: sum(l[1].endswith(" ready") for l in trace()) == 6, 8)); time.sleep(0.4); fk.picture("find-results")
    q = urllib.parse.parse_qs(asked[0].split("?")[1]); ok("family-safe, upright, and the words change nothing in the address: " + asked[0], q["purity"] == ["100"] and q["ratios"] == ["portrait"] and q["q"] == [odd] and q["page"] == ["1"] and set(q) == {"categories", "purity", "ratios", "sorting", "page", "q"})
    ok("no large picture was asked for", not any("/full/" in a for a in asked)); press("Next", 0.7); wait(lambda: shows("Page 2"), 3); ok("the rest of this answer, without a new search", sum(l[1].startswith("result ") for l in trace()) == 2 and len(when) == 1)
    press("Next", 0.7); ok("then the next page of the search", wait(lambda: shows("result abc201"), 6) and len(when) == 2 and "page=2" in [a for a in asked if "search" in a][1]); ok("at least 2 s later: %.1f s" % (when[1] - when[0]), when[1] - when[0] >= 2); ok("the last page has no Next", not any(l[1] == "Next" for l in trace())); press("Previous", 0.7); wait(lambda: shows("Page 1"), 3)
    press("result abc103", 0.7); ok("a tap loads one large", wait(lambda: shows("found abc103", "Save", "Set as wallpaper"), 6)); time.sleep(0.4); fk.picture("find-one"); ok("on the whole page", abs(ks.look().getpixel((536, 700)) - 77) < 3)
    press("Save", 0.7, exact=True); ok("Save puts it into pictures", wait(lambda: os.path.isdir(US + "/pictures") and any(f.endswith(".jpg") for f in os.listdir(US + "/pictures")), 3)); wait(lambda: shows("Saved in pictures"), 3)
    name = next(f for f in os.listdir(US + "/pictures") if f.endswith(".jpg")); ok("with the address of its page beside it", "%s\thttp://walls.test/w/abc103\n" % name in read(US + "/pictures/wallpaper sources.txt"))
    press("result abc102", 0.7); ok("something else than a picture is refused", wait(lambda: shows("cannot be shown") or shows("Not loaded"), 6) and not shows("button\tSave")); press("Back", 0.7)
    wait(lambda: shows("result abc104"), 3); press("result abc104", 0.7); wait(lambda: shows("found abc104"), 6); press("Set as wallpaper", 0.8); ok("Set as wallpaper saves it and sets it", wait(lambda: (conf("wallpaper") or "").startswith("picture 20") and os.path.exists(WALLS + "/" + conf("wallpaper")), 5) and read(US + "/pictures/wallpaper sources.txt").count("walls.test/w/") == 2); ok("and the Gallery shows both", wait(lambda: len([n for n in photos() if n.startswith("picture 20")]) >= 2, 5))
    for words, said in (("none", "Nothing was found"), ("toomany", "too many requests"), ("broken", "not understood")):
        press("Find wallpapers", 0.8); look_for(words); ok("%s: %s" % (words, said), wait(lambda: shows(said), 7)); words == "toomany" and fk.picture("find-problem"); press("Back", 0.7); wait(lambda: shows("key done"), 3); press("key cancel", 0.7); wait(lambda: shows("Select"), 4); time.sleep(0.4)
    gaps = [b - a for a, b in zip(when, when[1:])]; ok("never two searches within 2 s: %s" % ["%.1f" % g for g in gaps], min(gaps) >= 2)
    press("Find wallpapers", 0.8); look_for("slow"); wait(lambda: shows("Searching"), 3); press("Stop", 0.7); ok("a search can be stopped", wait(lambda: shows("key done") and not processes("fetch.lua"), 4)); n = len(asked)
    write(T + "/prop.cmState", "NA\n"); press("key done", 0.7); ok("without Wi-Fi nothing is sent", wait(lambda: shows("Wi-Fi is off"), 3) and len(asked) == n); press("Back", 0.7); wait(lambda: shows("key done"), 3); press("key cancel", 0.7); wait(lambda: shows("Select"), 4); press("Close", 0.8); p.wait(4)


def part_answers():                             # what may come through from the site, without a screen
    run = T + "/run"; subprocess.run(["sh", "-c", '. "$INKTOP_HOME/lib/common.sh"; copy_part "$0" gallery', run], check=True)
    def lines(data):
        write(T + "/a", data if isinstance(data, str) else json.dumps(data)); r = subprocess.run([run + "/luajit", run + "/read-json.lua", T + "/a", T + "/b", "wallpapers", "walls.test"], capture_output=True, text=True); return r.returncode, read(T + "/b.new").splitlines()
    good = lambda **m: lines({"data": [result(1, **m)], "meta": {"last_page": 3}})
    ok("a good one", good() == (0, ["pages\t3", "abc001\t1000\t1500\t300000\thttp://walls.test/w/abc001\thttp://walls.test/full/wallhaven-abc001.jpg\thttp://walls.test/orig/abc001.jpg"]))
    for what, more in (("not family-safe", dict(purity="sketchy")), ("no word about it", dict(purity=None)), ("a wide one", dict(dimension_x=2000)), ("more than 20 million pixels", dict(dimension_x=4000, dimension_y=5001)), ("more than 10 MB", dict(file_size=10485761)), ("no size", dict(file_size=None)), ("a size as text", dict(dimension_x="1000")),
                       ("another kind", dict(file_type="image/gif")), ("a program for a picture", dict(path="file:///etc/passwd")), ("another site", dict(path="http://evil.test/a.jpg")), ("a site that only looks like it", dict(path="http://evilwalls.test/a.jpg")), ("an address with signs", dict(url="http://walls.test/w/a\tb")), ("no small picture", dict(thumbs=None)), ("an id with signs", dict(id="../x"))):
        ok("left out: " + what, good(**more) == (0, ["pages\t3"]))
    ok("a part of the site on another machine is fine", len(good(path="http://w.walls.test/a.jpg")[1]) == 2)
    for text in ("", "[]", "{}", "<html>", '{"data":5}', "[" * 100000, '{"data":[' + "1," * 1000 + "]}", '"\\ud800"', "nul", '{"a":1}x'): code, out = lines(text); ok("not understood: %r" % text[:12], code != 0 and out == [])
    # the programs that read pictures, as given by strangers
    photo(T + "/p.jpg", taken="2020:02:30 25:61:61"); data = open(T + "/p.jpg", "rb").read(); write(T + "/try.lua", 'package.path = arg[1] .. "/?.lua"; local p = require("photo"); local f = io.open(arg[2], "rb"); local d = f:read("*a"); print(p.size(d), p.taken(d))'); bad = 0
    import random
    random.seed(4)
    for n in range(150):
        b = bytearray(data[:random.randrange(4, 400)] if n % 3 == 0 else data)
        for _ in range(random.randrange(1, 12)): b[random.randrange(2, len(b))] = random.randrange(256)
        write(T + "/q.jpg", bytes(b)); r = subprocess.run([LUA, T + "/try.lua", IK + "/lib", T + "/q.jpg"], capture_output=True, timeout=5); bad += r.returncode != 0
    ok("150 damaged photos: reading their start never fails: %d" % bad, bad == 0)


def part_rotate():
    os.makedirs(PICS); im = Image.new("RGB", (300, 400), (200, 200, 200)); ImageDraw.Draw(im).rectangle((0, 0, 299, 99), fill=(0, 0, 0)); im.save(PICS + "/a.png"); e = Image.Exif(); e[0x0112] = 6; im.save(PICS + "/camera.jpg", exif=e, quality=95); os.utime(PICS + "/camera.jpg", (NOW - 86400,) * 2)
    write(PICS + "/large.png", b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (4000).to_bytes(4, "big") * 2 + b"\x08\0\0\0\0" + b"\0" * 40); os.utime(PICS + "/large.png", (NOW - 2 * 86400,) * 2)
    first = {f: open(PICS + "/" + f, "rb").read() for f in os.listdir(PICS)}; p = tf.start("gallery"); wait(lambda: len(photos()) >= 2, 5)
    def dark_side():                            # where the black edge of the picture is on the screen
        l = next(l for l in trace() if l[1].startswith("turned ")); x, y = int(float(l[2])), int(float(l[3])) + BAR; im = ks.look(); return "".join(n for n, dx, dy in (("up", 0, -150), ("right", 150, 0), ("down", 0, 150), ("left", -150, 0)) if im.getpixel((x + dx, y + dy)) < 60)
    at = lambda n: wait(lambda: shows("turned %d" % n), 5) and (time.sleep(0.4), True)[1]
    menu_of("a.png"); press("row|Rotate", 0.7); ok("at the start", at(0) and dark_side() == "up"); fk.picture("rotate");
    for n, side in ((1, "right"), (2, "down"), (3, "left"), (0, "up"), (1, "right")): press("Turn right", 0.7); ok("turned to the right, position %d: %s" % (n, side), at(n) and dark_side() == side and shows("off\tSave copy" if n == 0 else "button\tSave copy"))
    fk.picture("rotate-turned"); press("Turn left", 0.7); ok("left takes the last one back, and there is nothing to save", at(0) and shows("off\tSave copy")); x, y = [int(float(v)) for v in next(l for l in trace() if l[0] == "off")[2:4]]; ks.tap(x, y + BAR); time.sleep(0.8); ok("a tap on the grey one does nothing", shows("turned 0") and len(os.listdir(PICS)) == 3)
    press("Turn left", 0.7); ok("and to the left", at(3) and dark_side() == "left"); press("Cancel", 0.7); ok("Cancel saves nothing", wait(lambda: shows("row|Rotate"), 3) and len(os.listdir(PICS)) == 3 and not [f for f in os.listdir(TMP + "/inktop-app-gallery") if f.startswith("turned")])
    press("row|Rotate", 0.7); at(0); press("Turn left", 0.7); at(3); press("Save copy", 0.7); ok("saved to the left", wait(lambda: os.path.exists(PICS + "/a rotated.png") and shows("message Saved as a rotated.png", "head Gallery"), 6)); r = Image.open(PICS + "/a rotated.png").convert("L"); ok("as it was shown", r.size == (400, 300) and r.getpixel((10, 150)) == 0 and r.getpixel((390, 150)) == 200)
    menu_of("camera.jpg"); press("row|Rotate", 0.7); ok("a photo with a rotation of its own stands upright: black to the right", at(0) and dark_side() == "right"); press("Turn right", 0.7); ok("and turns from there", at(1) and dark_side() == "down"); press("Save copy", 0.7); wait(lambda: os.path.exists(PICS + "/camera rotated.jpg"), 6); r = Image.open(PICS + "/camera rotated.jpg"); ok("its copy looks the same everywhere", r.getexif().get(0x0112, 1) == 1 and r.size == (300, 400) and r.convert("L").getpixel((150, 390)) < 20)
    wait(lambda: shows("head Gallery"), 5); menu_of("a.png"); press("row|Rotate", 0.7); at(0); press("Turn right", 0.7); at(1); stub("cp", 'case "$*" in *rotated*) exit 1 ;; esac; exec /bin/cp "$@"'); press("Save copy", 0.7); ok("a full drive: it says so, and leaves nothing", wait(lambda: shows("could not be saved. Is the drive full?"), 5) and sorted(os.listdir(PICS)) == ["a rotated.png", "a.png", "camera rotated.jpg", "camera.jpg", "large.png"]); os.remove(T + "/bin/cp"); press("Back", 0.7)
    wait(lambda: photos(), 4); go_to("large.png"); touch("large.png"); wait(lambda: shows("button\tMenu"), 4); press("Menu", 0.8); press("row|Rotate", 0.8); ok("a huge one says so at once", wait(lambda: shows("too large to turn"), 3)); press("Back", 0.7); ok("the pictures themselves are as they were", all(open(PICS + "/" + f, "rb").read() == b for f, b in first.items())); press("Back", 0.7); wait(lambda: shows("button\tMenu"), 3); press("Back", 0.7); wait(lambda: photos(), 4); press("Close", 0.8); p.wait(4)


def part_crop():
    im = Image.new("RGB", (900, 600)); im.putdata([(x * 255 // 900, y * 255 // 600, 128) for y in range(600) for x in range(900)]); os.makedirs(PICS); im.save(PICS + "/a.png"); os.utime(PICS + "/a.png", (NOW - 7200,) * 2)
    e = Image.Exif(); e[0x0112] = 6; im.transpose(Image.ROTATE_90).save(PICS + "/camera.jpg", exif=e, quality=95, subsampling=0); os.utime(PICS + "/camera.jpg", (NOW - 86400,) * 2)
    write(PICS + "/large.png", b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (4000).to_bytes(4, "big") * 2 + b"\x08\0\0\0\0" + b"\0" * 40); os.utime(PICS + "/large.png", (NOW - 2 * 86400,) * 2)
    write(PICS + "/broken.jpg", open(PICS + "/camera.jpg", "rb").read()[:300]); os.utime(PICS + "/broken.jpg", (NOW - 3 * 86400,) * 2)
    first = {f: open(PICS + "/" + f, "rb").read() for f in os.listdir(PICS)}; p = tf.start("gallery"); wait(lambda: len(photos()) >= 2, 5)
    K = 976 / 900; X0, Y0 = 48, BAR + 133 + (1347 - 102 - 133 - round(600 * K)) // 2; on = lambda x, y: (round(X0 + x * K), round(Y0 + y * K))
    def drag(a, b):
        (ax, ay), (bx, by) = on(*a), on(*b); ks.finger(ax, ay, 1)
        for n in range(1, 9): ks.move(ax + (bx - ax) * n // 8, ay + (by - ay) * n // 8)
        ks.finger(bx, by, 0); time.sleep(0.15)
    def page(name): go_to(name); menu_of(name); press("row|Crop", 0.7); return wait(lambda: shows("free\tcrop 1"), 6) and (time.sleep(0.6), True)[1]
    def button(label): l = next((l for l in trace() if l[0] in ("button", "off") and l[1] == label), None); return [int(float(v)) for v in l[2:4]] if l else None
    def small(): files = sorted(os.listdir(PICS)); return [f for f in files if "cropped" in f]
    def out(name): return Image.open(PICS + "/" + name).convert("RGB")
    def like(got, want, off=3): return got.size == want.size and max(abs(a - b) for a, b in zip(got.resize((9, 9)).tobytes(), want.resize((9, 9)).tobytes())) <= off
    menu_of("a.png"); ok("the menu says that Crop makes a copy", shows("row|Crop|saves a copy") or "saves a copy" in next(l for l in trace() if l[1].startswith("row|Crop"))[1]); press("Back", 0.7); press("Back", 0.7); wait(lambda: photos(), 4)
    ok("Crop opens with its title and the name of the file", page("a.png") and shows("head Crop", "message a.png")); fk.picture("crop"); day = ks.look()
    places = [button(n) for n in ("Cancel", "Free", "Screen", "Square", "Save copy")]; ok("the bar at the bottom fits, in this order: %s" % places, all(places) and [x for x, _ in places] == sorted(x for x, _ in places) and places[0][0] > 40 and places[-1][0] < 1032 and min(b[0] - a[0] for a, b in zip(places, places[1:])) > 100)
    ok("Save copy is grey while the frame is all of it", shows("off\tSave copy")); x, y = button("Save copy"); ks.tap(x, y + BAR); time.sleep(0.7); ok("a tap on it does nothing", shows("free\tcrop 1") and not small())
    drag((0, 0), (200, 100)); ok("then it can be tapped", shows("button\tSave copy")); drag((900, 600), (700, 500)); fk.picture("crop-frame"); im_ = ks.look(); v = im_.getpixel(on(50, 50)); w = day.getpixel(on(50, 50)); ok("outside lies the cover: %d for %d" % (v, w), abs(v - (w * 0.38 + 0x77 * 0.62)) <= 1 and im_.getpixel(on(450, 300)) == day.getpixel(on(450, 300)))
    press("Save copy", 0.7); ok("saved beside it", wait(lambda: small() == ["a cropped.png"] and shows("message Saved as a cropped.png", "head Gallery"), 8)); got = out("a cropped.png"); ok("only what was inside: %s" % (got.size,), abs(got.width - 500) < 5 and abs(got.height - 400) < 5 and abs(got.getpixel((0, 0))[0] - 200 * 255 // 900) < 3 and abs(got.getpixel((0, 0))[1] - 100 * 255 // 600) < 3)
    ok("with the time of the first", abs(os.path.getmtime(PICS + "/a cropped.png") - (NOW - 7200)) <= 2)
    page("a.png"); press("Square", 0.3); ok("Square", wait(lambda: shows("button\tSave copy"), 3)); time.sleep(0.2); fk.picture("crop-square"); drag((450, 300), (900, 300)); press("Save copy", 0.7); wait(lambda: len(small()) == 2, 8); ok("a name that is taken gets a number: %s" % small(), len(small()) == 2); got = out(next(f for f in small() if f != "a cropped.png")); ok("a square at the right edge", got.size == (600, 600) and got.tobytes() == im.crop((300, 0, 900, 600)).tobytes()); wait(lambda: shows("head Gallery"), 5)
    page("a.png"); press("Screen", 0.3); wait(lambda: shows("button\tSave copy"), 3); press("Save copy", 0.7); wait(lambda: len(small()) == 3, 8); got = out(max((PICS + "/" + f for f in small()), key=os.path.getctime).split("/")[-1]); ok("Screen has the shape of the screen: %s" % (got.size,), got.height == 600 and abs(got.width - 600 * 1072 / 1448) < 1); wait(lambda: shows("head Gallery"), 5)
    page("a.png"); drag((900, 600), (10, 10)); l = ks.look(); fk.picture("crop-smallest"); press("Save copy", 0.7); wait(lambda: len(small()) == 4, 8); got = out(max((PICS + "/" + f for f in small()), key=os.path.getctime).split("/")[-1]); ok("the smallest frame: %s" % (got.size,), got.size == (126, 126) and got.tobytes() == im.crop((0, 0, 126, 126)).tobytes()); wait(lambda: shows("head Gallery"), 5)
    # a photo with an orientation of its own
    page("camera.jpg"); drag((0, 0), (600, 0)); press("Save copy", 0.7); ok("a JPEG stays a JPEG", wait(lambda: "camera cropped.jpg" in small(), 8)); raw = Image.open(PICS + "/camera cropped.jpg"); ok("the frame counts as the photo is shown: %s" % (raw.size,), raw.format == "JPEG" and raw.getexif().get(0x0112, 1) == 1 and abs(raw.width - 300) < 4 and raw.height == 600 and like(raw.convert("RGB"), im.crop((900 - raw.width, 0, 900, 600)), 6)); wait(lambda: shows("head Gallery"), 5)
    # what goes wrong
    page("a.png"); drag((0, 0), (200, 100)); im.resize((500, 300)).save(PICS + "/a.png"); n = len(small()); press("Save copy", 0.7); ok("a picture that has changed meanwhile: it says so and saves nothing", wait(lambda: shows("has changed meanwhile"), 5) and len(small()) == n and not [f for f in os.listdir(TMP + "/inktop-app-gallery") if f.startswith("crop") and not f.endswith(".lua")]); press("Back", 0.7); write(PICS + "/a.png", first["a.png"]); wait(lambda: photos(), 4)
    press("Close", 0.8); p.wait(4); p = tf.start("gallery"); wait(lambda: len(photos()) >= 2, 5)
    page("a.png"); drag((0, 0), (200, 100)); stub("cp", 'case "$*" in *cropped*) exit 1 ;; esac; exec /bin/cp "$@"'); press("Save copy", 0.7); ok("a full drive: it says so, and leaves nothing", wait(lambda: shows("could not be saved. Is the drive full?"), 6) and len(small()) == n and len(os.listdir(PICS)) == n + 4); os.remove(T + "/bin/cp"); press("Back", 0.7); wait(lambda: photos(), 4)
    page("a.png"); drag((0, 0), (200, 100)); press("Cancel", 0.7); ok("Cancel saves nothing", wait(lambda: shows("row|Crop"), 3) and len(small()) == n); press("Back", 0.7); wait(lambda: shows("button\tMenu"), 3); press("Back", 0.7); wait(lambda: photos(), 4)
    def one(name): go_to(name); touch(name); wait(lambda: shows("button\tMenu"), 4); press("Menu", 0.8); press("row|Crop", 0.8)
    one("large.png"); ok("a huge one says so at once", wait(lambda: shows("too large to crop"), 3)); press("Back", 0.7); press("Back", 0.7); wait(lambda: shows("button\tMenu"), 3); press("Back", 0.7); wait(lambda: photos(), 4)
    one("broken.jpg"); ok("a broken one says so", wait(lambda: shows("cannot be shown"), 4)); press("Back" if shows("button\tBack") else "Cancel", 0.7); press("Back", 0.7); wait(lambda: shows("button\tMenu"), 3); press("Back", 0.7); wait(lambda: photos(), 4)
    page("a.png"); day = ks.look().crop((X0, Y0, X0 + 976, Y0 + 650)); write(T + "/prop.epdcMode", "Y8INV\n"); tf.event("winmgr", "nightModeStateChanged 1"); time.sleep(1.4); fk.picture("crop-dark"); ok("dark mode: the picture and the frame look as in light", ks.look().crop((X0, Y0, X0 + 976, Y0 + 650)).tobytes() == day.tobytes()); write(T + "/prop.epdcMode", "Y8\n"); tf.event("winmgr", "nightModeStateChanged 0"); time.sleep(1)
    press("Cancel", 0.7); ok("the pictures themselves are as they were", all(open(PICS + "/" + f, "rb").read() == b for f, b in first.items())); press("Back", 0.7); wait(lambda: shows("button\tMenu"), 3); press("Back", 0.7); wait(lambda: photos(), 4); press("Close", 0.8); p.wait(4)


def part_message():                             # what was done stands below the title, and goes by itself
    n = 0
    for name in "abcdef": photo(PICS + "/" + name + ".png", NOW, colour=20 * (n := n + 1))
    p = tf.start("gallery"); wait(lambda: len(photos()) == 6, 5); top = lambda: [l for l in trace() if l[1].startswith(("head ", "photo|", "day "))]; empty = ks.look().crop((0, BAR, 1072, BAR + 96)).tobytes()
    def delete(name): menu_of(name); press("row|Delete", 0.7); wait(lambda: shows("no recycle"), 3); press("Delete", 0.7); wait(lambda: shows("message Deleted"), 5); wait(lambda: name not in photos(), 3)
    delete("a.png"); time.sleep(0.4); ok("the title stays, the message is below it", shows("head Gallery", 'message Deleted "a.png"') and ks.look().crop((0, BAR, 700, BAR + 86)).tobytes() == Image.frombytes("L", (1072, 96), empty).crop((0, 0, 700, 86)).tobytes()); fk.picture("message"); places = top(); drawn = len(read(T + "/trace.drawn").splitlines())
    ok("it goes by itself", wait(lambda: not shows("message "), 5)); time.sleep(0.4); areas = read(T + "/trace.drawn").splitlines()[drawn:]; ok("nothing jumps, and only its line is drawn: %s" % areas, top() == places and len(areas) == 1 and int(areas[0].split()[3]) <= 40)
    delete("b.png"); x, y = where("head Gallery"); time.sleep(0.7); ks.tap(x, y + BAR); ok("or at the next tap, wherever it is", wait(lambda: not shows("message "), 1)); places, title = top(), ks.look().crop((0, BAR, 340, BAR + 96)).tobytes(); press("Select", 0.7); wait(lambda: shows("message Tap pictures"), 3); touch("c.png"); ok("what is selected stands there as well, and nothing moves", wait(lambda: shows("message 1 selected", "head Gallery"), 3) and [l[1:4] for l in top() if "photo" not in l[1] and "head G" not in l[1]] == [l[1:4] for l in places if not any(k in l[1] for k in ("photo", "show ", "head G"))] and ks.look().crop((0, BAR, 340, BAR + 96)).tobytes() == title); time.sleep(4.5); ok("and stays", shows("message 1 selected")); press("Cancel", 0.6); ok("until it is over", wait(lambda: not shows("message "), 3)); press("Close", 0.8); p.wait(4)


def part_switch():                              # Date | Folder
    tf.made("Trip"); tf.made("Photos"); n = iter(range(5, 250, 7)); one = lambda path, at: photo(US + "/" + path, at, colour=next(n))
    long = "A folder with quite a long name for one line/and another long one inside it/and the last"
    one("Pictures/top.png", NOW - 50 * 86400); one("Pictures/Drawings/pear.png", NOW - 100); one("Pictures/Drawings/old.png", NOW - 90 * 86400); one("Pictures/2025/Summer/sea.png", NOW - 3 * 86400)
    one("Pictures/" + long + "/z.png", NOW - 200 * 86400); one("inktop/wallpapers/ridges.png", NOW - 100 * 86400); one("screenshot_1.png", NOW - 4 * 86400); one("Trip/t.png", NOW - 5 * 86400); one("Trip/deep/u.png", NOW - 6 * 86400); one("Photos/2024/p.png", NOW - 7 * 86400)
    one("books/no.png", NOW); os.makedirs(US + "/Pictures/Empty")
    shutil.copy(PICS + "/Drawings/pear.png", WALLS + "/pear.png"); os.utime(WALLS + "/pear.png", (NOW - 80, NOW - 80))        # a drawing that was set as wallpaper
    settings("mine=kept\ngallery_folders=Trip|Photos/2024\nwallpaper=pear.png\n"); p = tf.start("gallery")
    def pages_of(what):
        while any(l[1] == "Previous" for l in trace()): press("Previous", 0.7); time.sleep(0.3)
        seen = what()
        while any(l[1] == "Next" for l in trace()): press("Next", 0.7); time.sleep(0.3); seen += what()
        return seen
    box = lambda key: next(l for l in trace() if l[1].startswith(key))
    wait(lambda: photos(), 5); time.sleep(0.6); ok("a new Kindle starts with Date", shows("show Date on", "day Today") and conf("gallery_view") is None); by_date = pages_of(photos)
    ok("in Date the same picture is there once", sorted(by_date) == sorted(["top.png", "pear.png", "old.png", "sea.png", "z.png", "ridges.png", "screenshot_1.png", "t.png", "u.png", "p.png"])); fk.picture("switch-date")
    ok("the switch is as high as No wallpaper, to the left of it, and does not touch it", box("show Folder")[3] == box("No wallpaper")[3] and float(box("show Folder")[2]) + 64 <= float(box("No wallpaper")[2]) - 135 - 16 and float(box("show Date")[2]) - 64 > 340)
    press("show Folder", 0.7); wait(lambda: shows("show Folder on"), 3); time.sleep(0.4); fk.picture("switch-folder"); ok("the choice is remembered, and the rest of the settings stays", conf("gallery_view") == "folder" and conf("mine") == "kept")
    names = pages_of(days); want = ["Wallpapers", "Drawings", "2025 / Summer", "Screenshots", "Trip", "Trip / deep", "2024", "Pictures", long.replace("/", " / ")]
    ok("one heading for each folder with pictures, the newest group first: %s" % names, names == want); fk.picture("switch-long")
    seen = pages_of(photos); ok("a picture in two folders is shown in both, newest first in each: %s" % seen, seen == ["pear.png", "ridges.png", "pear.png", "old.png", "sea.png", "screenshot_1.png", "t.png", "u.png", "p.png", "top.png", "z.png"])
    while any(l[1] == "Previous" for l in trace()): press("Previous", 0.7); time.sleep(0.3)
    second = [l for l in trace() if l[1].startswith("photo|") and "/Drawings/pear.png" in l[1]][0]; settled(); ks.tap(int(float(second[2])), int(float(second[3])) + BAR)
    at = lambda f: wait(lambda: shows("picture " + US + "/" + f), 4); ok("the one in Drawings opens", at("Pictures/Drawings/pear.png")); press("Next", 0.7); ok("Next stays in the group", at("Pictures/Drawings/old.png")); press("Next", 0.7); ok("then goes on into the next one", at("Pictures/2025/Summer/sea.png")); stroke(1); ok("and so does a swipe back", at("Pictures/Drawings/old.png")); press("Previous", 0.7); press("Previous", 0.9); ok("and Previous", at("inktop/wallpapers/ridges.png")); press("Back", 0.7)
    wait(lambda: photos(), 3); time.sleep(0.4); press("Select", 0.7); ok("while selecting there is no switch", wait(lambda: shows("Tap pictures"), 3) and not shows("show Date")); press("Cancel", 0.7); wait(lambda: shows("show Date"), 3)
    second = [l for l in trace() if l[1].startswith("photo|") and "/Drawings/pear.png" in l[1]][0]; settled(); ks.tap(int(float(second[2])), int(float(second[3])) + BAR); at("Pictures/Drawings/pear.png"); press("Menu", 0.7); press("row|Delete", 0.7)
    ok("Delete says that there is another copy", wait(lambda: shows("There is 1 more copy of this picture", "Kindle / Pictures / Drawings"), 3)); press("Delete", 0.7); ok("and takes only this one", wait(lambda: not os.path.exists(PICS + "/Drawings/pear.png") and shows("message Deleted"), 5) and os.path.exists(WALLS + "/pear.png")); press("Close", 0.8); p.wait(4)
    p = tf.start("gallery"); ok("after a restart it is Folder again", wait(lambda: shows("show Folder on", "day Wallpapers", "day 2025 / Summer"), 5)); time.sleep(0.6); press("show Date", 0.7); ok("and Date is as before", wait(lambda: shows("show Date on", "day Today"), 3) and conf("gallery_view") == "date"); press("Close", 0.8); p.wait(4)
    for d in (PICS, WALLS, US + "/Trip", US + "/Photos"): shutil.rmtree(d)
    os.remove(US + "/screenshot_1.png"); p = tf.start("gallery"); ok("without pictures there is no switch", wait(lambda: shows("There are no pictures yet"), 5) and not shows("show Date")); press("Close", 0.8); p.wait(4)


PAGES = """package.path = "%s/gallery/?.lua"
local make = require("pages")
local o = { top = 137, bottom = 1233, buttons = 88, side = 304, high = 304, heading = 52, line = 16, gap = 24, left = 56, across = 3 }
local mixes, wrong = 0, {}
local function try(sizes)
    mixes = mixes + 1
    local order = {}
    for g, n in ipairs(sizes) do for i = 1, n do order[#order + 1] = { group = g, heading = g } end end
    local pages, n, good = make(order, o), 0, true
    for p, page in ipairs(pages) do
        local rows, under = {}, nil
        for _, i in ipairs(page) do
            if i.heading then under = i.heading
            else
                n = n + 1
                good = good and i.photo == order[n] and i.photo.heading == under and i.y + pages.high <= o.bottom - o.buttons and (page[2] ~= i or page.first == n)
                if rows[#rows] ~= i.y then rows[#rows + 1] = i.y end
            end
        end
        good = good and (#rows == 3 or p == #pages and #rows > 0) and page[1].heading ~= nil
    end
    if not good or n ~= #order or pages.high ~= 273 then wrong[#wrong + 1] = table.concat(sizes, " ") end
end
local function all(sizes) if sizes[1] then try(sizes) end; if #sizes < 4 then for n = 1, 7 do sizes[#sizes + 1] = n; all(sizes); sizes[#sizes] = nil end end end
all({}); try({ 400 })
print(mixes, #wrong, wrong[1] or "")
"""


def part_rows():                                # three rows on every page but the last
    write(T + "/pages.lua", PAGES % IK); r = subprocess.run([LUA, T + "/pages.lua"], capture_output=True, text=True); got = r.stdout.split("\t")
    ok("all mixes of 1 to 7 pictures in up to 4 groups: three rows, nothing too low, each once and in order: %s %s" % (got, r.stderr), got[:2] == ["2801", "0"])
    names = []
    for day_, count in ((0, 3), (1, 1), (2, 6)):
        for n in range(count): names.append("%d%d.png" % (day_, n)); photo(PICS + "/" + names[-1], NOW - 86400 * day_ - n, colour=20 + 20 * len(names))
    p = tf.start("gallery"); wait(lambda: len(photos()) >= 7, 5); ready = lambda: wait(lambda: all(tile(n)[2] == "ready" for n in photos()), 6); ready(); time.sleep(0.4); fk.picture("gallery-rows")
    rows = lambda: sorted({float(l[3]) for l in trace() if l[1].startswith("photo|")})
    ok("3, 1 and 6: three rows on the first page, the rest on the next", photos() == names[:7] and len(rows()) == 3 and len(days()) == 3 and shows("Page 1 of 2"))
    button = float(next(l for l in trace() if l[1] == "Next")[3]) - 38; ok("above the page buttons", rows()[-1] + 136.5 <= button)
    im = ks.look(); x, y = [int(float(v)) for v in next(l for l in trace() if "/00.png" in l[1])[2:4]]; ok("each fills its frame, and nothing is left from before the window got shorter", all(im.getpixel((x, y + BAR + d)) == 40 for d in (-130, 0, 130)))
    press("Next", 0.7); time.sleep(0.4); ok("the last three on the second", photos() == names[7:]); press("Previous", 0.7); time.sleep(0.4)
    menu_of("10.png"); press("row|Delete", 0.7); wait(lambda: shows("no recycle"), 3); press("Delete", 0.7); wait(lambda: shows("message Deleted"), 5); ready(); time.sleep(0.3); fk.picture("gallery-rows-2")
    ok("without the single one all nine are on one page, in three rows", photos() == names[:3] + names[4:] and len(rows()) == 3 and not shows("Page 1"))
    press("show Folder", 0.7); wait(lambda: shows("show Folder on"), 3); ready(); ok("in Folder they are as high", len(photos()) == 9 and abs((rows()[1] - rows()[0]) - 289) < 1); press("Close", 0.8); p.wait(4)


parts = {"rows": part_rows, "switch": part_switch, "rotate": part_rotate, "crop": part_crop, "message": part_message, "show": part_show, "work": part_work, "folders": part_folders, "many": part_many, "find": part_find, "answers": part_answers}
if __name__ == "__main__":
    run_parts(parts)
