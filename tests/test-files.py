#!/usr/bin/env python3
"""Runs Files, its keyboard and actions on a computer. It does not test a real Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-files.py [part] [folder for pictures]
"""
import os, shutil, subprocess, time, zipfile
from PIL import Image
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

logs += [TMP + "/inktop-files.log"]


def start(part="files", *words):
    for f in ("/trace", "/trace.drawn"):
        if os.path.exists(T + f):
            os.remove(T + f)
    p = subprocess.Popen(["sh", IK + "/app.sh", part] + list(words), stdin=subprocess.DEVNULL)
    good = wait(lambda: os.path.exists(T + "/trace.drawn"), 6)
    ks.shrink(); time.sleep(0.5)
    ok(part + " opens", good)
    return p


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
    for d in ("system", "koreader", "kmc", "libkh"):
        os.makedirs(US + "/" + d, exist_ok=True)
    write(US + "/.hidden", "x"); write(US + "/notes.txt", "Hello from a file\nsecond line\n"); write(US + "/book 2.epub", "x" * 3000); write(US + "/book 10.epub", "x")
    pic(US + "/Pictures/a.png"); pic(US + "/Pictures/b.jpg"); pic(US + "/Pictures/c.gif")
    write(US + "/Pictures/broken.png", b"\x89PNG\r\n\x1a\nxx")
    os.symlink("/etc", US + "/outside")


def part_browse():
    content(); p = start()
    ok("the drive is called Kindle, folders first, numbers in order", shows("head Files") and rows() == ["Actions", "documents", "Pictures", "book 2.epub", "book 10.epub", "notes.txt", "outside"])
    fk.picture("files"); ok("folders say how much they hold", shows("Pictures|Pictures|4 items", "documents|documents|empty")); ok("the way to this folder", shows("At Kindle"))
    ok("system folders and hidden files are not shown", not any(n in rows() for n in ("system", "koreader", "inktop", ".hidden")))
    tap("outside"); ok("a link is not followed", wait(lambda: shows("Kind: Link"), 3) and not shows("passwd")); tap("Back")
    tap("notes.txt"); ok("a text opens", wait(lambda: shows("Hello from a file"), 3)); fk.picture("files-text"); tap("Back")
    tap("book 2.epub"); ok("other files show details", wait(lambda: shows("Kind: Book", "3 KB (3000 bytes)"), 3)); fk.picture("files-details"); tap("Back")
    tap("Pictures"); ok("a folder opens", wait(lambda: rows() == ["a.png", "b.jpg", "broken.png", "c.gif"], 3)); fk.picture("files-folder")
    tap("a.png"); ok("a picture opens", wait(lambda: shows("picture " + US + "/Pictures/a.png"), 4)); fk.picture("files-picture"); ok("in the middle", ks.look().getpixel((536, 700)) == 120)
    tap("Next"); ok("the next picture", wait(lambda: shows("picture " + US + "/Pictures/b.jpg"), 4)); tap("Next"); ok("a broken one says so", wait(lambda: shows("This is not a JPEG"), 4)); tap("Next"); ok("and a GIF", wait(lambda: shows("Pictures/c.gif"), 4)); tap("Back")
    press("Back to Kindle", 0.7); ok("back to the first folder", wait(lambda: shows("head Files"), 3))
    x, y = where("row|" + US + "/notes.txt"); time.sleep(0.6)
    ks.finger(x, y + BAR, 1); time.sleep(0.1); ks.finger(x + 60, y + BAR, 1); time.sleep(0.9); ok("a moving finger is not a long press", not shows("Delete")); ks.finger(x + 60, y + BAR, 0); time.sleep(0.6)
    if shows("Hello"): tap("Back")
    for n in range(30): write(US + "/Many/file %d.xyz" % n, "")
    write(US + "/Many/long.txt", "\n".join("Line %d of a long text with some words in it" % n for n in range(400)))
    tap("Many") if "Many" in rows() else None
    tap("Pictures"); press("Back to Kindle", 0.7); time.sleep(0.4); tap("Many"); ok("a long folder has pages", wait(lambda: shows("Page 1 of 4"), 3))
    fk.picture("files-pages"); first = rows(); tap("Next"); time.sleep(0.4); ok("Next and Previous", shows("Page 2 of 4") and not set(first) & set(rows())); tap("Previous"); time.sleep(0.4); ok("and back", rows() == first)
    for _ in range(3): tap("Next"); time.sleep(0.2)
    tap("long.txt"); time.sleep(0.6); ok("a long text has pages", shows("Line 0 of", "Next")); fk.picture("files-long"); seen = read(T + "/trace"); tap("Next"); time.sleep(0.5); ok("which go on", read(T + "/trace") != seen and shows("Previous")); tap("Back")
    computer(True); ok("a computer takes the drive: Files says so", wait(lambda: shows("The drive is in use by a computer"), 3)); fk.picture("files-drive"); computer(False); ok("and goes on afterwards", wait(lambda: shows("head Many"), 4))
    tap("Close"); p.wait(4); ok("Close ends it, with nothing left", wait(lambda: not processes("inktop-app-files") and not processes("ev.volumd"), 3))


def part_work():
    content(); p = start()
    tap("New"); time.sleep(0.4); fk.picture("keyboard")
    typing("My Box"); time.sleep(0.2); ok("the keyboard types, with shift: " + typed(), typed() == "My Box")
    n = len(read(T + "/trace.drawn").splitlines()); key("a"); time.sleep(0.3)
    areas = [tuple(map(int, l.split())) for l in read(T + "/trace.drawn").splitlines()[n:]]; ok("only the key and the text are drawn: %s" % areas, all(a[3] <= 100 for a in areas) and len(areas) <= 4)
    press("key delete"); time.sleep(0.1); ok("delete", typed() == "My Box")
    x, y = where("key 1-1-10"); ks.finger(x, y + BAR, 1); time.sleep(0.1); fk.picture("keyboard-pressed"); ok("a key inverts while it is touched", ks.look().getpixel((x - 36, y + BAR - 30)) < 40); ks.finger(x, y + BAR, 0); press("key delete"); time.sleep(0.2)
    keys = [l for l in trace() if l[1].startswith("key ")]; ok("every key is there", len(keys) == 33)
    press("key done"); ok("a folder is made", wait(lambda: os.path.isdir(US + "/My Box"), 3)); time.sleep(0.5); ok("and shown", "My Box" in rows() and shows("My Box was made"))
    tap("New"); typing("my box"); press("key done"); time.sleep(0.4); os.path.exists(US + "/my box") and os.rmdir(US + "/my box"); time.sleep(0.2)
    if shows("key done"): press("key cancel")
    tap("New"); typing("My Box"); press("key done"); time.sleep(0.5); ok("a name that is taken is refused", shows("already something with this name")); press("key clear"); typing("a/b"); press("key done"); time.sleep(0.4); ok("and so is a slash", shows("cannot contain")); fk.picture("keyboard-problem"); press("key cancel"); time.sleep(0.4)
    ok("Cancel goes back", shows("Select"))

    at = find("notes.txt"); [(ks.button(n, 1), ks.button(n, 0)) for n in range(2, 10)]; time.sleep(1); ok("buttons 2 to 9 are no finger", shows("Select") and rows() and not shows("Hello"))
    ks.hold(*at, 0.65); ok("held for 0.65 s: not yet, and it has not opened", shows("Select") and not shows("Hello")); time.sleep(0.3); ok("then the menu, with the finger still down", "Rename" in rows()); ks.finger(*at, 0); time.sleep(0.4); ok("and lifting it does nothing", "Rename" in rows()); tap("Back")
    at = find("notes.txt"); ks.quick(*at); ok("a quick tap opens it", wait(lambda: shows("Hello from a file"), 3)); tap("Back")
    hold_row("notes.txt"); ok("a long press opens the menu", all(w in rows() for w in ("Open", "Select", "Rename", "Copy", "Move", "Delete", "Details")) and "Set as wallpaper" not in all_rows()); fk.picture("files-menu")
    tap("Rename"); time.sleep(0.3); ok("Rename starts with the old name", typed() == "notes.txt"); press("key clear", 0.4); typing("it's $(x) & more.txt"); time.sleep(0.2); print("     typed: " + typed()); press("key done"); ok("a name full of signs", wait(lambda: os.path.exists(US + "/it's $(x) & more.txt"), 3)); time.sleep(0.4)
    hold_row("it's $(x) & more.txt"); tap("Copy"); time.sleep(0.4); ok("Copy waits for a folder", shows("Paste here", "open the folder")); fk.picture("files-paste"); tap("My Box"); tap("Paste here"); ok("and pastes", wait(lambda: read(US + "/My Box/it's $(x) & more.txt").startswith("Hello"), 3)); time.sleep(0.4)
    press("Back to Kindle", 0.7); hold_row("it's $(x) & more.txt"); tap("Copy"); tap("My Box"); tap("Paste here"); time.sleep(0.8)
    ok("the same name again: it asks for another", typed() == "it's $(x) & more 2.txt"); press("key done"); ok("and never writes over", wait(lambda: len(os.listdir(US + "/My Box")) == 2, 3)); time.sleep(0.4)
    press("Back to Kindle", 0.7); hold_row("My Box"); tap("Move"); tap("My Box"); tap("Paste here"); time.sleep(0.5); ok("a folder does not go into itself", shows("cannot go into itself") and os.path.isdir(US + "/My Box")); tap("Back")
    press("Back to Kindle", 0.9)
    hold_row("My Box"); tap("Move"); tap("Pictures"); tap("Paste here"); ok("Move moves", wait(lambda: os.path.isdir(US + "/Pictures/My Box") and not os.path.exists(US + "/My Box"), 3))
    tap("Select"); tap("a.png"); tap("b.jpg"); time.sleep(0.3); ok("several files", shows("2 selected")); fk.picture("files-select"); tap("Actions"); time.sleep(0.3); ok("their menu has no Rename", "Rename" not in rows() and "Zip" in rows())
    tap("Delete"); time.sleep(0.4); ok("Delete asks, with the number", shows("Delete 2 files and folders?", "cannot be undone")); fk.picture("files-delete"); tap("Cancel"); time.sleep(0.3); ok("Cancel deletes nothing, and the files are still selected", os.path.exists(US + "/Pictures/a.png") and shows("2 selected")); tap("Cancel")
    hold_row("My Box"); tap("Delete"); time.sleep(0.4); ok("a folder is named", shows('Delete "My Box"?', "everything in it")); tap("Delete"); ok("and deleted", wait(lambda: not os.path.exists(US + "/Pictures/My Box"), 3))
    press("Back to Kindle", 0.7); hold_row("documents"); ok("Amazon's documents folder has no Delete, Move or Rename", not {"Delete", "Move", "Rename"} & set(all_rows())); tap("Back")
    hold_row("outside"); ok("nor has a link", not {"Delete", "Move", "Copy", "Zip"} & set(all_rows())); tap("Back"); tap("Close"); p.wait(4)


def part_actions():
    content()
    act = lambda name, text: write(IK + "/actions/" + name, text)
    act("args.sh", '#!/bin/sh\n# Name: Show arguments\n# For: any\n# Select: many\nfor a; do echo "[$a]"; done > "%s/args"; pwd >> "%s/args"; echo first; echo "All $# done"\n' % (T, T))
    act("fail.sh", '#!/bin/sh\n# Name: Fails\n# For: *.epub, text\necho "It went wrong here"; exit 3\n')
    act("ask.sh", '#!/bin/sh\n# Name: Asks\n# For: folder\n# Ask: What shall it be?\n# Confirm: yes\necho "got $INKTOP_ANSWER"\n')
    act("slow.sh", '#!/bin/sh\n# Name: Slow\n# For: book\n(sleep 7141 & sleep 7142) &\nsleep 7143\n')
    act("flood.sh", '#!/bin/sh\n# Name: Flood\n# For: book\nyes\n')
    act("noname.sh", "#!/bin/sh\n# For: any\necho x\n"); act("badfor.sh", "#!/bin/sh\n# Name: Bad kind\n# For: sofa\necho x\n"); act(".secret.sh", "#!/bin/sh\n# Name: Secret\n# For: any\n")
    write(US + "/evil.sh", "#!/bin/sh\n# Name: Evil\n# For: any\ntouch %s/evil\n" % T)
    p = start()
    hold_row("notes.txt"); ok("the menu has the actions that fit", {"Show arguments", "Fails", "Zip"} <= set(all_rows()) and not {"Slow", "Asks", "Secret", "Evil", "Set as wallpaper"} & set(all_rows()))
    ok("broken ones are listed as such", {"noname.sh", "badfor.sh"} <= set(all_rows())); fk.picture("files-actions")
    tap("badfor.sh"); time.sleep(0.3); ok("with the reason", shows("can't be used", "sofa")); tap("Back")
    hold_row("notes.txt"); tap("Fails"); ok("a failure shows what it said", wait(lambda: shows("Fails did not work", "It went wrong here"), 3)); tap("Back")
    write(US + "/two words.txt", "x"); act("late.sh", "#!/bin/sh\n# Name: Late\n# For: text\necho late\n"); hold_row("notes.txt"); ok("a new action shows up without a restart", "Late" in all_rows()); tap("Late"); ok("its last line is the message", wait(lambda: shows("text late"), 3))
    ok("and the folder was read again", "two words.txt" in rows())
    tap("Select"); tap("two words.txt"); tap("notes.txt"); tap("Actions"); tap("Show arguments"); ok("names stay whole, and the folder is the working folder", wait(lambda: read(T + "/args") == "[%s/notes.txt]\n[%s/two words.txt]\n%s\n" % (US, US, US), 3)); time.sleep(0.3); ok("message", shows("All 2 done"))
    press("Menu", 0.7); time.sleep(0.4); ok("the folder has a menu of its own", {"Asks", "Save from link"} <= set(all_rows()) and "Delete" not in rows()); tap("Asks"); time.sleep(0.4); ok("Ask", shows("What shall it be?")); typing("a b'c"); press("key done"); time.sleep(0.4); ok("Confirm", shows("Are you sure?")); tap("Yes"); ok("the answer arrives", wait(lambda: shows("got a b'c"), 3))
    hold_row("book 2.epub"); tap("Slow"); ok("a slow one can be stopped", wait(lambda: shows("Working...", "Stop"), 3)); fk.picture("files-busy"); ok("it runs", wait(lambda: subprocess.run(["pgrep", "-f", "^sleep 714[123]"], capture_output=True).returncode == 0, 2)); tap("Stop"); ok("with everything it started", wait(lambda: subprocess.run(["pgrep", "-f", "^sleep 714[123]"], capture_output=True).returncode != 0, 3)); time.sleep(0.3); ok("and says so", shows("Stopped")); tap("Back")
    hold_row("book 2.epub"); tap("Flood"); ok("endless output is stopped", wait(lambda: shows("wrote too much"), 6)); tap("Back")
    hold_row("book 2.epub"); tap("Slow"); time.sleep(0.6); computer(True); ok("a computer takes the drive: the action ends", wait(lambda: shows("in use by a computer") and subprocess.run(["pgrep", "-f", "^sleep 714[123]"], capture_output=True).returncode != 0, 4)); computer(False); wait(lambda: shows("head Files"), 4)
    ok("nothing outside the two folders ever ran", not os.path.exists(T + "/evil")); tap("Close"); p.wait(4)


def part_builtin():
    content(); write(IK + "/settings.conf", "takeover=off\nwallpaper=old.png\n"); pic(IK + "/wallpapers/a.png", colour=10)
    write(US + "/link.txt", "See http://pictures.test/x.png for it\n"); write(US + "/Zipped/one.txt", "hello " * 5000); write(US + "/Zipped/deep/two \u00e9.bin", os.urandom(9000)); write(US + "/Zipped/empty.txt", "")
    with zipfile.ZipFile(US + "/evil.zip", "w") as z: z.writestr("../../evil.txt", "x")
    with zipfile.ZipFile(US + "/good.zip", "w") as z: z.writestr("in/side.txt", "inside")
    write(US + "/bad.zip", "nothing"); p = start()
    tap("Pictures"); hold_row("a.png"); tap("Set as wallpaper"); ok("Set as wallpaper copies the picture and never writes over one", wait(lambda: "wallpaper=a 2.png" in read(IK + "/settings.conf"), 3) and Image.open(IK + "/wallpapers/a 2.png").getpixel((0, 0)) == 120 and Image.open(IK + "/wallpapers/a.png").getpixel((0, 0)) == 10)
    ok("other settings stay", "takeover=off" in read(IK + "/settings.conf")); time.sleep(0.3); press("Back to Kindle", 0.7)
    hold_row("good.zip"); tap("Unzip here"); ok("Unzip here", wait(lambda: read(US + "/good/in/side.txt") == "inside", 3)); time.sleep(0.3)
    hold_row("good.zip"); tap("Unzip here"); ok("not a second time over it", wait(lambda: shows("already something named good"), 3)); tap("Back")
    hold_row("evil.zip"); tap("Unzip here"); time.sleep(0.8); ok("a zip that wants out is refused", shows("outside its own folder") and not os.path.exists(US + "/evil")); tap("Back")
    hold_row("bad.zip"); tap("Unzip here"); ok("a broken one says so", wait(lambda: shows("cannot be read"), 3)); tap("Back")
    hold_row("Zipped"); tap("Zip"); ok("Zip", wait(lambda: os.path.exists(US + "/Zipped.zip"), 4)); time.sleep(0.4)
    with zipfile.ZipFile(US + "/Zipped.zip") as z: ok("and the result is right", z.testzip() is None and z.read("Zipped/one.txt") == b"hello " * 5000 and z.read("Zipped/deep/two \u00e9.bin") == open(US + "/Zipped/deep/two \u00e9.bin", "rb").read() and os.path.getsize(US + "/Zipped.zip") < 11000)
    tap("link.txt"); time.sleep(0.4); tap("Copy text"); time.sleep(0.4); press("Menu", 0.7); tap("Save from link"); time.sleep(0.8); press("key paste"); time.sleep(0.2); ok("Paste", typed().startswith("See http://pictures.test")); press("key cancel"); time.sleep(0.3)
    tap("Close"); p.wait(4)


parts = {"browse": part_browse, "work": part_work, "actions": part_actions, "builtin": part_builtin}
if __name__ == "__main__":
    run_parts(parts)
