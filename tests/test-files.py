#!/usr/bin/env python3
"""Runs Files, its keyboard and actions on a computer. It does not test a real Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-files.py [part] [folder for pictures]
"""
import hashlib, os, shutil, signal, subprocess, time, zipfile
from PIL import Image
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

logs += [TMP + "/inktop-files.log"]


W = US + "/Desk"                                # a folder that New in Files has made


def start(part="files", *words):
    words = words or part == "files" and [W] or []
    for f in ("/trace", "/trace.drawn"):
        if os.path.exists(T + f):
            os.remove(T + f)
    p = subprocess.Popen(["sh", IK + "/app.sh", part] + list(words), stdin=subprocess.DEVNULL)
    good = wait(lambda: os.path.exists(T + "/trace.drawn"), 6)
    ks.shrink(); time.sleep(0.5)
    ok(part + " opens", good)
    return p


def made(*names):                               # as if New in Files had made these folders at the top of the drive
    write(IK + "/state/made-folders", "".join(hashlib.md5(("inktop made " + n).encode()).hexdigest() + "\t" + n + "\n" for n in names))


def rows():
    return [l[1].split("|")[2] for l in trace() if l[0] == "free" and l[1].startswith("row|")]


def find(label):                                # a row by its text, also on a later page
    time.sleep(0.62); settled()
    while any(l[1] == "Previous" and l[0] == "free" for l in trace()):
        press("Previous"); time.sleep(0.7); settled()
    for _ in range(9):
        for l in trace():
            if l[0] == "free" and l[1].startswith("row|") and l[1].split("|")[2] == label:
                return int(float(l[2])), int(float(l[3])) + BAR
        if not any(l[1] == "Next" and l[0] == "free" for l in trace()):
            return None
        press("Next"); time.sleep(0.7); settled()


def tap(label):                                 # a button or a free part, or else a row
    at = None if any(l[0] == "button" and l[1] == label for l in trace()) or label in ("Next", "Previous") else find(label)
    if at:
        return ks.tap(*at)
    press(label, 0.62)


def hold_row(label):
    at = find(label)
    ks.hold(*at); ks.finger(*at, 0)
    time.sleep(0.2)


def all_rows():                                 # the rows of every page, and back to the first
    out = rows()
    while any(l[1] == "Next" and l[0] == "free" for l in trace()):
        press("Next", 0.62); time.sleep(0.2); out += rows()
    while any(l[1] == "Previous" and l[0] == "free" for l in trace()):
        press("Previous", 0.62); time.sleep(0.2)
    return out


def key(label):                                 # a key of the keyboard, by what is on it
    here = lambda: [l for l in trace() if l[0] == "free" and l[1].startswith("key ") and (l[1].split(" ")[2:] or [""])[0] == label or l[1] == "key " + label]
    wait(here, 3)                               # after shift the page changes first
    l = here()[0]
    ks.tap(int(float(l[2])), int(float(l[3])) + BAR)


def typing(text):
    time.sleep(0.62); settled()
    for c in text:
        if c == " ":
            press("key space")
        elif c.isupper():
            press("key shift"); key(c)
        elif c.isalpha():
            if shows("key side abc"):
                press("key side")
            key(c)
        else:
            if shows("key side ?123"):
                press("key side")
            if not any(l[1].startswith("key ") and l[1].endswith(" " + c) for l in trace()):
                press("key shift"); time.sleep(0.05)          # the other signs
            key(c)
        time.sleep(0.03)


def typed():
    return next(l[1][6:] for l in trace() if l[1].startswith("typed"))


def pic(name, size=(600, 800), colour=120):
    os.makedirs(os.path.dirname(name), exist_ok=True)
    Image.new("L", size, colour).save(name)


def content():
    made("Desk")
    for d in ("system", "koreader", "kmc", "libkh", "Desk"):
        os.makedirs(US + "/" + d, exist_ok=True)
    write(W + "/.hidden", "x"); write(W + "/notes.txt", "Hello from a file\nsecond line\n"); write(W + "/book 2.epub", "x" * 3000); write(W + "/book 10.epub", "x")
    pic(W + "/Pictures/a.png"); pic(W + "/Pictures/b.jpg"); pic(W + "/Pictures/c.gif")
    write(W + "/Pictures/broken.png", b"\x89PNG\r\n\x1a\nxx")
    os.symlink("/etc", W + "/outside")


def part_browse():
    content(); p = start()
    ok("folders first, numbers in order", shows("head Desk") and rows() == ["Pictures", "book 2.epub", "book 10.epub", "notes.txt", "outside"])
    fk.picture("files"); ok("folders say how much they hold", shows("Pictures|Pictures|4 items")); ok("the way to this folder", shows("Back to Kindle", "Kindle / Desk"))
    tap("outside"); ok("a link is not followed", wait(lambda: shows("Kind: Link"), 3) and not shows("passwd")); tap("Back")
    tap("notes.txt"); ok("a text opens", wait(lambda: shows("Hello from a file"), 3)); fk.picture("files-text"); tap("Back")
    tap("book 2.epub"); ok("other files show details", wait(lambda: shows("Kind: Book", "3 KB (3000 bytes)"), 3)); fk.picture("files-details"); tap("Back")
    tap("Pictures"); ok("a folder opens", wait(lambda: rows() == ["a.png", "b.jpg", "broken.png", "c.gif"], 3)); fk.picture("files-folder")
    tap("a.png"); ok("a picture opens", wait(lambda: shows("picture " + W + "/Pictures/a.png"), 4)); fk.picture("files-picture"); ok("in the middle", ks.look().getpixel((536, 700)) == 120)
    tap("Next"); ok("the next picture", wait(lambda: shows("picture " + W + "/Pictures/b.jpg"), 4)); tap("Next"); ok("a broken one says so", wait(lambda: shows("This is not a JPEG"), 4)); tap("Next"); ok("and a GIF", wait(lambda: shows("Pictures/c.gif"), 4)); tap("Back")
    press("Back to Desk", 0.7); ok("back to the first folder", wait(lambda: shows("head Desk"), 3))
    x, y = where("row|" + W + "/notes.txt"); time.sleep(0.6)
    ks.finger(x, y + BAR, 1); time.sleep(0.1); ks.finger(x + 60, y + BAR, 1); time.sleep(0.9); ok("a moving finger is not a long press", not shows("Delete")); ks.finger(x + 60, y + BAR, 0); time.sleep(0.6)
    if shows("Hello"): tap("Back")
    for n in range(30): write(W + "/Many/file %d.xyz" % n, "")
    write(W + "/Many/long.txt", "\n".join("Line %d of a long text with some words in it" % n for n in range(400)))
    tap("Many") if "Many" in rows() else None
    tap("Pictures"); press("Back to Desk", 0.7); time.sleep(0.4); tap("Many"); ok("a long folder has pages", wait(lambda: shows("Page 1 of 4"), 3))
    fk.picture("files-pages"); first = rows(); tap("Next"); time.sleep(0.4); ok("Next and Previous", shows("Page 2 of 4") and not set(first) & set(rows())); tap("Previous"); time.sleep(0.4); ok("and back", rows() == first)
    for _ in range(3): tap("Next"); time.sleep(0.2)
    tap("long.txt"); time.sleep(0.6); ok("a long text has pages", shows("Line 0 of", "Next")); fk.picture("files-long"); seen = read(T + "/trace"); tap("Next"); time.sleep(0.5); ok("which go on", read(T + "/trace") != seen and shows("Previous")); tap("Back")
    computer(True); ok("a computer takes the drive: Files says so", wait(lambda: shows("The drive is in use by a computer"), 3)); fk.picture("files-drive"); computer(False); ok("and goes on afterwards", wait(lambda: shows("head Many"), 4))
    tap("Close"); p.wait(4); ok("Close ends it, with nothing left", wait(lambda: not processes("inktop-app-files") and not processes("ev.volumd"), 3))


def part_work():
    content(); p = start()
    tap("New"); time.sleep(0.4); fk.picture("keyboard")
    typing("My Box"); time.sleep(0.2); ok("the keyboard types, with shift: " + typed(), typed() == "My Box")
    n = len(read(T + "/trace.drawn").splitlines()); key("a"); time.sleep(0.4)
    areas = [tuple(map(int, l.split())) for l in read(T + "/trace.drawn").splitlines()[n:]]; ok("only the letter and the mark on the key are drawn: %s" % areas, len(areas) == 3 and all(a[2] * a[3] < 12000 for a in areas))
    press("key delete"); time.sleep(0.1); ok("delete", typed() == "My Box")
    x, y = where("key 1-1-10"); ks.finger(x, y + BAR, 1); time.sleep(0.1); fk.picture("keyboard-pressed"); im = ks.look(); ok("a key gets a small mark while it is touched, and is not inverted", im.getpixel((x, y + BAR + 38)) < 40 and im.getpixel((x - 36, y + BAR - 30)) > 200); ks.finger(x, y + BAR, 0); time.sleep(0.4); ok("and loses it", ks.look().getpixel((x, y + BAR + 38)) > 200); press("key delete"); time.sleep(0.2)
    keys = [l for l in trace() if l[1].startswith("key ")]; ok("every key is there", len(keys) == 33)
    press("key done"); ok("a folder is made", wait(lambda: os.path.isdir(W + "/My Box"), 3)); time.sleep(0.5); ok("and shown", "My Box" in rows() and shows("My Box was made"))
    tap("New"); typing("my box"); press("key done"); time.sleep(0.4); os.path.exists(W + "/my box") and os.rmdir(W + "/my box"); time.sleep(0.2)
    if shows("key done"): press("key cancel")
    tap("New"); typing("My Box"); press("key done"); time.sleep(0.5); ok("a name that is taken is refused", shows("already something with this name")); press("key clear"); typing("a/b"); press("key done"); time.sleep(0.4); ok("and so is a slash", shows("cannot contain")); fk.picture("keyboard-problem"); press("key cancel"); time.sleep(0.4)
    ok("Cancel goes back", shows("Select"))

    at = find("notes.txt"); [(ks.button(n, 1), ks.button(n, 0)) for n in range(2, 10)]; time.sleep(1); ok("buttons 2 to 9 are no finger", shows("Select") and rows() and not shows("Hello"))
    ks.hold(*at, 0.65); ok("held for 0.65 s: not yet, and it has not opened", shows("Select") and not shows("Hello")); time.sleep(0.3); ok("then the menu, with the finger still down", "Rename" in rows()); ks.finger(*at, 0); time.sleep(0.4); ok("and lifting it does nothing", "Rename" in rows()); tap("Back")
    at = find("notes.txt"); ks.quick(*at); ok("a quick tap opens it", wait(lambda: shows("Hello from a file"), 3)); tap("Back")
    hold_row("notes.txt"); ok("a long press opens the menu", all(w in rows() for w in ("Open", "Select", "Rename", "Copy", "Move", "Delete", "Details")) and "Set as wallpaper" not in all_rows()); fk.picture("files-menu")
    tap("Rename"); time.sleep(0.3); ok("Rename starts with the old name", typed() == "notes.txt"); press("key clear", 0.4); typing("it's $(x) & more.txt"); time.sleep(0.2); print("     typed: " + typed()); press("key done"); ok("a name full of signs", wait(lambda: os.path.exists(W + "/it's $(x) & more.txt"), 3)); time.sleep(0.4)
    hold_row("it's $(x) & more.txt"); tap("Copy"); time.sleep(0.4); ok("Copy waits for a folder", shows("Paste here", "open the folder")); fk.picture("files-paste"); tap("My Box"); tap("Paste here"); ok("and pastes", wait(lambda: read(W + "/My Box/it's $(x) & more.txt").startswith("Hello"), 3)); time.sleep(0.4)
    press("Back to Desk", 0.7); hold_row("it's $(x) & more.txt"); tap("Copy"); tap("My Box"); tap("Paste here"); time.sleep(0.8)
    ok("the same name again: it asks for another", typed() == "it's $(x) & more 2.txt"); press("key done"); ok("and never writes over", wait(lambda: len(os.listdir(W + "/My Box")) == 2, 3)); time.sleep(0.4)
    press("Back to Desk", 0.7); hold_row("My Box"); tap("Move"); tap("My Box"); tap("Paste here"); time.sleep(0.5); ok("a folder does not go into itself", shows("cannot go into itself") and os.path.isdir(W + "/My Box")); tap("Back")
    press("Back to Desk", 0.9)
    hold_row("My Box"); tap("Move"); tap("Pictures"); tap("Paste here"); ok("Move moves", wait(lambda: os.path.isdir(W + "/Pictures/My Box") and not os.path.exists(W + "/My Box"), 3))
    tap("Select"); tap("a.png"); tap("b.jpg"); time.sleep(0.3); ok("several files", shows("2 selected")); fk.picture("files-select"); tap("Actions"); time.sleep(0.3); ok("their menu has no Rename", "Rename" not in rows() and "Zip" in rows())
    tap("Delete"); time.sleep(0.4); ok("Delete asks, with the number", shows("Delete 2 files and folders?", "cannot be undone")); fk.picture("files-delete"); tap("Cancel"); time.sleep(0.3); ok("Cancel deletes nothing, and the files are still selected", os.path.exists(W + "/Pictures/a.png") and shows("2 selected")); tap("Cancel")
    hold_row("My Box"); tap("Delete"); time.sleep(0.4); ok("a folder is named", shows('Delete "My Box"?', "everything in it")); tap("Delete"); ok("and deleted", wait(lambda: not os.path.exists(W + "/Pictures/My Box"), 3))
    press("Back to Desk", 0.7); hold_row("outside"); ok("nor has a link", not {"Delete", "Move", "Copy", "Zip"} & set(all_rows())); tap("Back"); tap("Close"); p.wait(4)


def part_actions():
    content()
    act = lambda name, text: write(IK + "/actions/" + name, text)
    act("args.sh", '#!/bin/sh\n# Name: Show arguments\n# For: any\n# Select: many\nfor a; do echo "[$a]"; done > "%s/args"; pwd >> "%s/args"; echo first; echo "All $# done"\n' % (T, T))
    act("fail.sh", '#!/bin/sh\n# Name: Fails\n# For: *.epub, text\necho "It went wrong here"; exit 3\n')
    act("ask.sh", '#!/bin/sh\n# Name: Asks\n# For: folder\n# Ask: What shall it be?\n# Confirm: yes\necho "got $INKTOP_ANSWER"\n')
    act("slow.sh", '#!/bin/sh\n# Name: Slow\n# For: book\n(sleep 7141 & sleep 7142) &\nsleep 7143\n')
    act("flood.sh", '#!/bin/sh\n# Name: Flood\n# For: book\nyes\n')
    act("noname.sh", "#!/bin/sh\n# For: any\necho x\n"); act("badfor.sh", "#!/bin/sh\n# Name: Bad kind\n# For: sofa\necho x\n"); act(".secret.sh", "#!/bin/sh\n# Name: Secret\n# For: any\n")
    write(W + "/evil.sh", "#!/bin/sh\n# Name: Evil\n# For: any\ntouch %s/evil\n" % T)
    p = start()
    hold_row("notes.txt"); ok("the menu has the actions that fit", {"Show arguments", "Fails", "Zip"} <= set(all_rows()) and not {"Slow", "Asks", "Secret", "Evil", "Set as wallpaper"} & set(all_rows()))
    ok("broken ones are listed as such", {"noname.sh", "badfor.sh"} <= set(all_rows())); fk.picture("files-actions")
    tap("badfor.sh"); time.sleep(0.3); ok("with the reason", shows("can't be used", "sofa")); tap("Back")
    hold_row("notes.txt"); tap("Fails"); ok("a failure shows what it said", wait(lambda: shows("Fails did not work", "It went wrong here"), 3)); tap("Back")
    write(W + "/two words.txt", "x"); act("late.sh", "#!/bin/sh\n# Name: Late\n# For: text\necho late\n"); hold_row("notes.txt"); ok("a new action shows up without a restart", "Late" in all_rows()); tap("Late"); ok("its last line is the message", wait(lambda: shows("message late"), 3))
    ok("and the folder was read again", "two words.txt" in rows())
    tap("Select"); tap("two words.txt"); tap("notes.txt"); tap("Actions"); tap("Show arguments"); ok("names stay whole, and the folder is the working folder", wait(lambda: read(T + "/args") == "[%s/notes.txt]\n[%s/two words.txt]\n%s\n" % (W, W, W), 3)); time.sleep(0.3); ok("message", shows("All 2 done"))
    press("Menu", 0.7); time.sleep(0.4); ok("the folder has a menu of its own", {"Asks", "Save from link"} <= set(all_rows()) and "Delete" not in rows()); tap("Asks"); time.sleep(0.4); ok("Ask", shows("What shall it be?")); typing("a b'c"); press("key done"); time.sleep(0.4); ok("Confirm", shows("Are you sure?")); tap("Yes"); ok("the answer arrives", wait(lambda: shows("got a b'c"), 3))
    hold_row("book 2.epub"); tap("Slow"); ok("a slow one can be stopped", wait(lambda: shows("Working...", "Stop"), 3)); fk.picture("files-busy"); ok("it runs", wait(lambda: subprocess.run(["pgrep", "-f", "^sleep 714[123]"], capture_output=True).returncode == 0, 2)); tap("Stop"); ok("with everything it started", wait(lambda: subprocess.run(["pgrep", "-f", "^sleep 714[123]"], capture_output=True).returncode != 0, 3)); time.sleep(0.3); ok("and says so", shows("Stopped")); tap("Back")
    hold_row("book 2.epub"); tap("Flood"); ok("endless output is stopped", wait(lambda: shows("wrote too much"), 6)); tap("Back")
    hold_row("book 2.epub"); tap("Slow"); time.sleep(0.6); computer(True); ok("a computer takes the drive: the action ends", wait(lambda: shows("in use by a computer") and subprocess.run(["pgrep", "-f", "^sleep 714[123]"], capture_output=True).returncode != 0, 4)); computer(False); wait(lambda: shows("head Desk"), 4)
    ok("nothing outside the two folders ever ran", not os.path.exists(T + "/evil")); tap("Close"); p.wait(4)


def part_builtin():
    content(); write(IK + "/settings.conf", "takeover=off\nwallpaper=old.png\n"); pic(IK + "/wallpapers/a.png", colour=10)
    write(W + "/link.txt", "See http://pictures.test/x.png for it\n"); write(W + "/Zipped/one.txt", "hello " * 5000); write(W + "/Zipped/deep/two \u00e9.bin", os.urandom(9000)); write(W + "/Zipped/empty.txt", "")
    with zipfile.ZipFile(W + "/evil.zip", "w") as z: z.writestr("../../evil.txt", "x")
    with zipfile.ZipFile(W + "/good.zip", "w") as z: z.writestr("in/side.txt", "inside")
    write(W + "/bad.zip", "nothing"); p = start()
    tap("Pictures"); hold_row("a.png"); tap("Set as wallpaper"); ok("Set as wallpaper copies the picture and never writes over one", wait(lambda: "wallpaper=a 2.png" in read(IK + "/settings.conf"), 3) and Image.open(IK + "/wallpapers/a 2.png").getpixel((0, 0)) == 120 and Image.open(IK + "/wallpapers/a.png").getpixel((0, 0)) == 10)
    ok("other settings stay", "takeover=off" in read(IK + "/settings.conf")); time.sleep(0.3); press("Back to Desk", 0.7)
    hold_row("good.zip"); tap("Unzip here"); ok("Unzip here", wait(lambda: read(W + "/good/in/side.txt") == "inside", 3)); time.sleep(0.3)
    hold_row("good.zip"); tap("Unzip here"); ok("not a second time over it", wait(lambda: shows("already something named good"), 3)); tap("Back")
    hold_row("evil.zip"); tap("Unzip here"); time.sleep(0.8); ok("a zip that wants out is refused", shows("outside its own folder") and not os.path.exists(W + "/evil")); tap("Back")
    hold_row("bad.zip"); tap("Unzip here"); ok("a broken one says so", wait(lambda: shows("cannot be read"), 3)); tap("Back")
    hold_row("Zipped"); tap("Zip"); ok("Zip", wait(lambda: os.path.exists(W + "/Zipped.zip"), 4)); time.sleep(0.4)
    with zipfile.ZipFile(W + "/Zipped.zip") as z: ok("and the result is right", z.testzip() is None and z.read("Zipped/one.txt") == b"hello " * 5000 and z.read("Zipped/deep/two \u00e9.bin") == open(W + "/Zipped/deep/two \u00e9.bin", "rb").read() and os.path.getsize(W + "/Zipped.zip") < 11000)
    tap("link.txt"); time.sleep(0.4); tap("Copy text"); time.sleep(0.4); press("Menu", 0.7); tap("Save from link"); time.sleep(0.8); press("key paste"); time.sleep(0.2); ok("Paste", typed().startswith("See http://pictures.test")); press("key cancel"); time.sleep(0.3)
    tap("Close"); p.wait(4)


def part_protected():                           # the top of the drive, and what belongs to programs. The rule itself: test-places.py
    content(); [write(US + "/" + n + "/run") for n in ("kterm", "verso", "extensions", "audible", "System Volume Information", "Nobody knows")]; pic(US + "/kterm/shot.png"); pic(US + "/screenshot_1.png"); write(US + "/loose.txt", "x"); write(US + "/documents/Terminal.sh"); write(US + "/documents/dictionaries/en.azw")
    write(US + "/documents/Book.azw3", "book"); write(US + "/documents/Book.sdr/page", "42"); os.makedirs(US + "/books"); with_zip = lambda n, inside: zipfile.ZipFile(n, "w").writestr(inside, "x"); with_zip(US + "/documents/tool.zip", "in/run.sh"); with_zip(US + "/documents/good.zip", "in/a.txt"); write(US + "/documents/link.txt", "http://pictures.test/x.png")
    p = start("files", US); changing = {"Select", "Rename", "Copy", "Move", "Delete", "Zip", "Unzip here", "Save from link"}
    ok("only what can be used is shown: %s" % rows(), shows("head Files", "At Kindle") and rows() == ["Actions", "books", "Desk", "documents", "screenshot_1.png"]); fk.picture("files-top")
    for name in ("books", "documents", "Actions"): hold_row(name); ok(name + " itself stays", not (changing - {"Save from link"}) & set(all_rows())); tap("Back")
    hold_row("screenshot_1.png"); ok("a screenshot can be moved and deleted", {"Move", "Delete"} <= set(all_rows()) and "Zip" not in all_rows()); tap("Rename"); time.sleep(0.3); press("key clear", 0.4); typing("shot.png"); press("key done"); time.sleep(0.5); ok("a refusal comes in words, on the page with the name", shows("Nothing can be put at the top") and os.path.exists(US + "/screenshot_1.png")); press("key cancel"); time.sleep(0.4)
    press("Menu", 0.7); tap("Show system files"); time.sleep(0.6); found = all_rows(); ok("Show system files shows all of it: %s" % found, {"kterm", "verso", "extensions", "audible", "System Volume Information", "Nobody knows", "inktop", "koreader", "loose.txt"} <= set(found)); fk.picture("files-locks")
    hold_row("kterm"); ok("but only to look at", rows()[0] == "Open" and "Details" in rows() and not changing & set(all_rows())); tap("Details"); time.sleep(0.4); ok("and why", shows("belongs to the Kindle or to a program", "inside books, documents or pictures")); tap("Back")
    tap("kterm"); time.sleep(0.5); ok("inside there is no Select and no New", shows("shot.png") and not shows("button\tSelect") and not shows("button\tNew")); hold_row("shot.png"); ok("and nothing that changes it", not changing & set(all_rows()) and "Set as wallpaper" in all_rows()); tap("Back"); press("Back to Kindle", 0.7)
    press("Menu", 0.7); tap("Hide system files"); time.sleep(0.6); ok("and Hide system files", "kterm" not in all_rows())
    tap("documents"); time.sleep(0.6); ok("documents: no scripts, dictionaries or reading data: %s" % rows(), rows() == ["Book.azw3", "good.zip", "link.txt", "tool.zip"]); hold_row("tool.zip"); tap("Unzip here"); ok("a zip with a script is not unpacked there", wait(lambda: shows("There is a script", "in/run.sh"), 3) and not os.path.exists(US + "/documents/tool")); tap("Back"); hold_row("good.zip"); tap("Unzip here"); ok("another one is", wait(lambda: os.path.exists(US + "/documents/good/in/a.txt"), 3)); time.sleep(0.4)
    hold_row("Book.azw3"); tap("Move"); time.sleep(0.4); press("Back to Kindle", 0.7); time.sleep(0.4); ok("nothing can be pasted at the top", shows("open the folder") and not shows("Paste here")); tap("books"); tap("Paste here"); ok("a book goes with its reading data", wait(lambda: read(US + "/books/Book.sdr/page") == "42" and os.path.exists(US + "/books/Book.azw3"), 3) and not os.path.exists(US + "/documents/Book.sdr")); time.sleep(0.4); press("Back to Kindle", 0.7)
    tap("New"); typing("Trip"); press("key done"); ok("New makes a folder at the top", wait(lambda: os.path.isdir(US + "/Trip") and "Trip" in read(IK + "/state/made-folders"), 3)); time.sleep(0.4); hold_row("Trip"); ok("which can be changed", {"Rename", "Move", "Delete"} <= set(all_rows())); tap("Delete"); time.sleep(0.4); made("Desk"); tap("Delete"); time.sleep(0.8); ok("the rule is asked again at the moment of the change", shows("belongs to the Kindle or to a program") and os.path.isdir(US + "/Trip")); tap("Back"); tap("Close"); p.wait(4)


def part_typing():                              # as fast as it can come, and everything that could get lost on the way
    os.makedirs(W); made("Desk"); p = start(); tap("New"); time.sleep(0.8)
    places = {l[1].split(" ")[-1]: (int(float(l[2])), int(float(l[3])) + BAR) for l in trace() if l[1].startswith("key ")}; line = next(l for l in trace() if l[1].startswith("typed")); line_y = int(float(line[3])) + BAR
    def fast(word, gap=0.0):
        for c in word: ks.quick(*places[c]); time.sleep(gap)
    def shown(): return ks.look().crop((56, line_y - 44, 700, line_y + 44))
    def fresh():                                # the same text, but the whole page drawn again
        w = cover(); time.sleep(0.2); gone(w); time.sleep(0.4); return shown()
    for gap in (0, 0.01, 0.04, 0.1):
        n = len(read(T + "/trace.drawn").splitlines()); word = "qwertyuiopasdfghjklz"; fast(word, gap); time.sleep(0.6); ok("20 letters, %d ms apart: %s" % (gap * 1000, typed()), typed() == word); drawn = len(read(T + "/trace.drawn").splitlines()) - n; ok("  %d drawings" % drawn, drawn <= (45 if gap < 0.03 else 62))
        a = shown(); ok("  what stands there is what a new drawing gives", a.tobytes() == fresh().tobytes()); fk.picture("typing"); press("key clear"); time.sleep(0.5)
    a, b = places["a"], places["l"]; ks.finger(*a, 1); ks.move(*b); ks.finger(*b, 0); time.sleep(0.3); ok("a finger that slides off has typed its letter: " + typed(), typed() == "a")
    d = places["Del"]; fast("bcd"); ks.finger(*d, 1); time.sleep(1.2); ks.finger(*d, 0); time.sleep(0.4); ok("Delete held takes one letter: " + typed(), typed() == "abc"); [ks.quick(*d) for _ in range(6)]; time.sleep(0.5); ok("tapped quickly it takes all, and then nothing", typed() == ""); ok("the line is empty", fresh().tobytes() == shown().tobytes())
    ks.quick(*places["Shift"]); time.sleep(0.4); fast("ab"); time.sleep(0.5); ok("Shift counts for one letter: " + typed(), typed() == "Ab"); ks.quick(*places["Shift"]); fast("cd"); time.sleep(0.5); ok("also when the letters come at once: " + typed(), typed() == "AbCd"); press("key clear"); time.sleep(0.4)
    word = "wide words make a long line".replace(" ", "") * 3; fast(word, 0.01); time.sleep(0.5); ok("a text longer than the line: its end shows", typed() == word and shown().tobytes() == fresh().tobytes()); fk.picture("typing-long"); [ks.quick(*d) for _ in range(len(word) - 5)]; time.sleep(0.6); ok("and back to a short one: " + typed(), typed() == word[:5] and shown().tobytes() == fresh().tobytes())
    ks.quick(*places["q"]); press("key done"); ok("Done right after a letter takes it along", wait(lambda: os.path.isdir(W + "/" + word[:5] + "q"), 3)); time.sleep(0.5)
    tap("New"); time.sleep(0.8); ks.finger(*places["q"], 1); w = cover(); time.sleep(0.3); gone(w); ks.finger(*places["q"], 0); time.sleep(0.4); ok("another window over it while a finger is down", typed() == "q"); ks.finger(*places["w"], 1); computer(True); ok("a computer takes the drive while a finger is down", wait(lambda: shows("in use by a computer"), 3)); ks.finger(*places["w"], 0); time.sleep(0.4); computer(False); wait(lambda: shows("button\tNew"), 4)
    tap("New"); time.sleep(0.8); ks.finger(*places["e"], 1); p.send_signal(signal.SIGTERM); [os.kill(n, signal.SIGTERM) for n in processes("files.lua")]; ks.finger(*places["e"], 0); ok("it ends with a finger down", wait(lambda: not processes("inktop-app-files"), 4)); ok("and without an error: " + read(TMP + "/inktop-files.log"), "traceback" not in read(TMP + "/inktop-files.log"))


def part_touch():                               # Fast keys: the touch screen itself, here a pipe that gets what a real one would say
    import struct
    os.makedirs(W); made("Desk"); device = T + "/root/dev/input/event7"; os.makedirs(os.path.dirname(device)); os.mkfifo(device); pipe = os.open(device, os.O_RDWR | os.O_NONBLOCK); write(IK + "/settings.conf", "fast_keys=yes\n")
    write(T + "/root/proc/bus/input/devices", 'I: Bus=0019\nN: Name="gpio-keys"\nH: Handlers=event0\n\nI: Bus=0018\nN: Name="goodix-ts"\nP: Phys=\nH: Handlers=kbd event7\nB: ABS=1\n\n')
    def say(*events): os.write(pipe, b"".join(struct.pack("llHHi", 0, 0, *e) for e in events + ((0, 0, 0),)))
    ids = iter(range(1, 9999)); down = lambda at, slot=0: say((3, 47, slot), (3, 57, next(ids)), (3, 53, at[0]), (3, 54, at[1])); up = lambda slot=0: say((3, 47, slot), (3, 57, -1))
    def second(at): ks.XT.XTestFakeMotionEvent(ks.d, -1, *at, 0); ks.button(2, 1); ks.button(2, 0)
    held = lambda: any(os.readlink("/proc/%d/fd/%s" % (n, f)) == device for n in processes("files.lua") for f in os.listdir("/proc/%d/fd" % n) if os.path.lexists("/proc/%d/fd/%s" % (n, f)))
    p = start(); ok("without a keyboard the touch screen is left alone", not held()); tap("New"); time.sleep(0.8); ok("the keyboard opens it", held())
    places = {l[1].split(" ")[-1]: (int(float(l[2])), int(float(l[3])) + BAR) for l in trace() if l[1].startswith("key ")}; now = lambda: (time.sleep(0.25), typed())[1]
    down(places["x"]); ok("at first it is not believed", now() == ""); ks.quick(*places["x"]); up(); ok("the press comes as well: one letter", now() == "x")
    down(places["y"]); ok("now a letter is there before the X server tells of it", now() == "xy"); ks.quick(*places["y"]); up(); ok("and is not counted twice", now() == "xy")
    ks.quick(*places["z"]); time.sleep(0.1); down(places["z"]); up(); ok("nor when the X server is first", now() == "xyz"); press("key clear"); time.sleep(0.5)
    for c in "aabbqqwertyuioplkjhg": down(places[c]); up(); ks.quick(*places[c])
    ok("20 letters as fast as possible, some twice: " + now(), typed() == "aabbqqwertyuioplkjhg"); press("key clear"); time.sleep(0.5)
    down(places["a"]); down(places["l"], 1); ks.finger(*places["a"], 1); second(places["l"]); up(); up(1); ks.finger(*places["a"], 0); ok("two thumbs at once: " + now(), typed() == "al"); second(places["k"]); ok("the second one's button alone types nothing", now() == "al")
    ks.quick(*places["m"]); ok("a letter that only the X server tells of is not lost", now() == "alm"); time.sleep(1.6); down(places["on"]); up(); ok("Done waits for the real press", now() == "alm")
    w = cover(); ok("covered: closed", wait(lambda: not held(), 2)); gone(w); time.sleep(0.4); ks.quick(*places["n"]); ok("then a letter opens it again", now() == "almn" and held()); lock(True); ok("asleep: closed", wait(lambda: not held(), 2)); lock(False); time.sleep(0.8); ks.quick(*places["o"]); ok("and awake it goes on", now() == "almno" and held()); time.sleep(1.6)
    for c in "abcd": down((5, 5)); up(); ks.quick(*places[c]); time.sleep(0.1)
    ok("places that do not fit: closed, and nothing is lost: " + now(), typed() == "almnoabcd" and not held()); ks.quick(*places["e"]); ok("not opened again", now() == "almnoabcde" and not held()); press("key cancel"); time.sleep(0.6)
    tap("New"); time.sleep(0.8); ok("the next keyboard tries again", held()); press("key cancel"); ok("and lets go when it closes", wait(lambda: not held(), 2)); tap("Close"); p.wait(4)
    write(IK + "/settings.conf", "fast_keys=no\n"); p = start(); tap("New"); time.sleep(0.8); ks.quick(*places["a"]); ok("switched off: never opened", now() == "a" and not held()); press("key cancel"); tap("Close"); p.wait(4)


def part_kindle():                              # the owner's two test pages, which are only ever copied to the Kindle by hand
    def page(name):
        for f in ("/trace", "/trace.drawn"): os.path.exists(T + f) and os.remove(T + f)
        p = subprocess.Popen(["sh", HERE + "/kindle/" + name], stdin=subprocess.DEVNULL); ok(name + " opens", wait(lambda: os.path.exists(T + "/trace.drawn"), 6)); ks.shrink(); time.sleep(0.6); return p
    before = {f: read(IK + "/" + f) for f in ("device.conf", "settings.conf")}; p = page("Dark Mode Test.sh"); light = fk.picture("dark-test-light"); write(T + "/prop.epdcMode", "Y8INV\n"); event("winmgr", "nightModeStateChanged"); ok("it follows dark mode", wait(lambda: shows("Now: dark"), 3)); time.sleep(0.6); im = fk.picture("dark-test-dark")
    x, y = where("3. Picture"); same = (56, y + BAR - 105, 56 + 320, y + BAR + 50); ok("text and box change, the picture does not", light.crop(same).tobytes() == im.crop(same).tobytes() and light.getpixel((20, 700)) == 255 and im.getpixel((20, 700)) == 0); write(T + "/prop.epdcMode", "Y8\n"); press("Close", 0.6); ok("and leaves nothing", p.wait(5) is not None and wait(lambda: not os.path.exists(TMP + "/inktop-dark-test") and not processes("dark-test"), 3))
    write(T + "/flashes", ""); stub("eips", 'echo "$*" >> "%s/flashes"' % T); p = page("Full Refresh Test.sh"); press("row|Make traces", 0); ok("Full Refresh Test: draws a grid", wait(lambda: shows("free\tgrid 5"), 3)); time.sleep(0.1); fk.picture("refresh-test"); ok("and takes it away", wait(lambda: shows("free\tgrid 0"), 4))
    press("row|3 eips", 0.3); ok("eips is asked", wait(lambda: read(T + "/flashes") == "-f \n", 3)); press("row|1 driver", 0.3); ok("a way that does not work says why", wait(lambda: shows("driver: the screen driver cannot be opened"), 3)); press("Close", 0.6); ok("and leaves nothing", p.wait(5) is not None and wait(lambda: not os.path.exists(TMP + "/inktop-refresh-test"), 3) and before == {f: read(IK + "/" + f) for f in before})
    p = page("Typing Test.sh"); ok("Typing Test: every step", shows("As it was", "5 No waiting", "Input devices"))
    for name in ("0 As it was", "5 No waiting", "6 Fast keys as well"):
        press("row|" + name, 0.7); ok(name + " opens a keyboard", wait(lambda: shows("typed", "head " + name), 5)); time.sleep(0.5); ks.shrink(); typing("the quick brown fox"); time.sleep(0.3); press("key done"); ok("  and measures: ", wait(lambda: shows("Input devices", name.split(" ")[0] + ": 19 touches, all right"), 5)); time.sleep(0.5); ks.shrink()
    fk.picture("typing-test"); print("     " + "\n     ".join(l[1] for l in trace() if "touches" in l[1])); press("Close", 0.8); ok("Close ends it, and nothing is changed", p.wait(5) is not None and not os.path.exists(TMP + "/inktop-typing-test") and before == {f: read(IK + "/" + f) for f in before} and read(TMP + "/inktop-typing.log").count("== ") == 3)


parts = {"kindle": part_kindle, "touch": part_touch, "typing": part_typing, "protected": part_protected, "browse": part_browse, "work": part_work, "actions": part_actions, "builtin": part_builtin}
if __name__ == "__main__":
    run_parts(parts)
