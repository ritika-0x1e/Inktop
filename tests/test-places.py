#!/usr/bin/env python3
"""What Inktop may change on the drive: every kind of change, both ends, against a pretended drive with programs on it. No screen, and no real Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-places.py
"""
import hashlib, os, shutil, subprocess, sys, tempfile
LUA = os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT to a luajit program")
HERE = os.path.dirname(os.path.abspath(__file__))
T = os.path.realpath(tempfile.mkdtemp())
US, IK, LIST = T + "/us", T + "/us/inktop", T + "/us/inktop/state/made-folders"
os.environ.update(INKTOP_US=US, INKTOP_HOME=IK, INKTOP_TMP=T + "/tmp", INKTOP_ROOT=T + "/root", INKTOP_TEST_LIB=HERE + "/../kindle/inktop/lib")
failed = []
PROGRAMS = ["kterm", "verso", "extensions", "audible", "System Volume Information", "inktop", "Nobody knows", "koreader", "system"]


def ok(what, good):
    print(("ok   " if good else "FAIL ") + what, flush=True)
    good or failed.append(what)


def write(path, text="x"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)


def fresh():
    shutil.rmtree(US, ignore_errors=True)
    for name in PROGRAMS: write(US + "/" + name + "/bin/run"); write(US + "/" + name + "/cover.png")
    for name in ("books/a.epub", "books/b.epub", "books/Shelf/c.epub", "documents/My book.azw3", "documents/Terminal.sh", "documents/dictionaries/en.azw", "documents/Downloads/x.azw", "documents/Mine/n.pdf", "pictures/p.png",
                 "documents/My book.sdr/page", "books/a.sdr/page", "documents/Mixed/tool.sh", "documents/Lonely/gone.sdr/page", "documents/Whole/w.epub", "documents/Whole/w.sdr/page",
                 "inktop/wallpapers/w.png", "screenshot_1.png", "other.png", "note.txt", "books/with tool/run.sh", "books/tool.sh"): write(US + "/" + name)
    os.makedirs(US + "/Made"); remember("Made"); os.symlink(US + "/kterm", US + "/pictures/link")
    write(T + "/root/proc/mounts", "/dev/loop/0 /mnt/base-us vfat rw 0 0\n"); write(T + "/tmp/new.png", "picture")


def line(name): return hashlib.md5(("inktop made " + name).encode()).hexdigest() + "\t" + name + "\n"
def remember(*names): write(LIST, "".join(map(line, names)))
def remembered(): return [l.split("\t")[1] for l in open(LIST).read().splitlines()] if os.path.exists(LIST) else None


def state():                                    # everything on the drive, with what is in it
    out = {}
    for folder, dirs, files in os.walk(US):
        for f in dirs + files:
            p = folder + "/" + f; out[p] = open(p).read() if os.path.isfile(p) and not os.path.islink(p) else "folder"
    return out


def run(*words):
    return subprocess.run([LUA, HERE + "/places-try.lua"] + [w if w[0] in "-/" or n == 0 or w == "all" else US + "/" + w for n, w in enumerate(words)], capture_output=True, text=True, timeout=20)


def refused(what, *words):                      # refused, in words, and nothing on the drive is different
    before = state(); r = run(*words); ok("refused: " + what, r.stdout.startswith("no ") and len(r.stdout) > 12 and state() == before)
    if not r.stdout.startswith("no "): print("     " + r.stdout + r.stderr)


def works(what, test, *words):
    r = run(*words); good = r.stdout == "done 0\n" and test(); ok(what, good)
    if not good: print("     " + r.stdout + r.stderr)


has = lambda *names: all(os.path.exists(US + "/" + n) for n in names)
gone = lambda *names: not any(os.path.lexists(US + "/" + n) for n in names)

fresh()
for name in PROGRAMS:
    refused("delete " + name, "delete", name); refused("delete inside " + name, "delete", name + "/cover.png"); refused("move " + name, "move", name, "books/" + name); refused("rename " + name, "move", name, name + " old")
    refused("move out of " + name, "move", name + "/cover.png", "pictures/cover.png"); refused("rename inside " + name, "move", name + "/cover.png", name + "/other.png")
    refused("move into " + name, "move", "pictures/p.png", name + "/p.png"); refused("copy into " + name, "copy", "pictures/p.png", name + "/p.png"); refused("new folder in " + name, "make", "-", name + "/new")
    refused("save a picture into " + name, "save", T + "/tmp/new.png", name + "/new.png"); refused("put into " + name, "put", T + "/tmp/new.png", name + "/new.png")
works("a copy out of a program only reads", lambda: has("pictures/cover.png", "kterm/cover.png"), "copy", "kterm/cover.png", "pictures/cover.png")
for path in ("Nobody knows./cover.png", "KTERM/cover.png", "pictures/../kterm/cover.png", "pictures/./p.png", "pictures/link/cover.png", "books/../inktop/wallpapers/w.png", "/etc/hostname", US, US + "/", T + "/us2/x"): refused("delete " + path.replace(T, ""), "delete", path); refused("copy to " + path.replace(T, "") + "-2", "copy", "books/b.epub", path + "-2")
for name in ("books", "documents", "pictures", "inktop/wallpapers"): refused(name + " itself: delete", "delete", name); refused("  move", "move", name, "books/" + name.replace("/", "-")); refused("  rename", "move", name, name + " 2")
refused("several, one of them a program's", "delete", "books/b.epub", "kterm"); ok("and then none of them is gone", has("books/b.epub"))
refused("over something that is there", "move", "books/b.epub", "books/a.epub"); refused("copy over something", "copy", "books/b.epub", "books/a.epub"); refused("a folder into itself", "move", "books/Shelf", "books/Shelf/in"); refused("something that is gone", "move", "books/none", "pictures/none")
refused("into the top folder: move", "move", "books/b.epub", "b.epub"); refused("  copy", "copy", "books/b.epub", "b.epub"); refused("  a folder", "copy", "books/Shelf", "Shelf"); refused("  save", "save", T + "/tmp/new.png", "new.png")
refused("other files in the top folder", "delete", "note.txt"); refused("another picture there", "delete", "other.png"); refused("a screenshot is not renamed there", "move", "screenshot_1.png", "screenshot_2.png")
os.rename(US + "/pictures", US + "/PICTURES"); works("capital letters do not matter", lambda: has("PICTURES/q.png"), "move", "PICTURES/p.png", "PICTURES/q.png")
fresh(); works("a screenshot moves", lambda: has("pictures/s.png") and gone("screenshot_1.png"), "move", "screenshot_1.png", "pictures/s.png"); fresh(); works("and is deleted", lambda: gone("screenshot_1.png"), "delete", "screenshot_1.png")
works("Wallpapers: rename", lambda: has("inktop/wallpapers/v.png"), "move", "inktop/wallpapers/w.png", "inktop/wallpapers/v.png"); works("  save", lambda: open(US + "/inktop/wallpapers/n.png").read() == "picture", "save", T + "/tmp/new.png", "inktop/wallpapers/n.png")
shutil.rmtree(US + "/pictures"); works("pictures is made when it is missing", lambda: has("pictures/n.png"), "save", T + "/tmp/new.png", "pictures/n.png")

# documents
fresh()
for name in ("Terminal.sh", "dictionaries", "dictionaries/en.azw", "Downloads", "Downloads/x.azw", "My book.sdr", "My book.sdr/page", "Mixed/tool.sh"): refused("documents: delete " + name, "delete", "documents/" + name); refused("  move", "move", "documents/" + name, "books/moved")
refused("a folder with a script in it", "delete", "documents/Mixed"); refused("  move", "move", "documents/Mixed", "books/Mixed"); refused("a folder with somebody's reading data", "delete", "documents/Lonely")
refused("a script into documents: copy", "copy", "books/tool.sh", "documents/tool.sh"); refused("  move", "move", "books/tool.sh", "documents/tool.sh"); refused("  by renaming", "move", "documents/Mine/n.pdf", "documents/Mine/n.sh"); refused("  in a folder", "copy", "books/with tool", "documents/with tool"); refused("  into dictionaries", "copy", "books/b.epub", "documents/dictionaries/b.epub"); refused("  a folder with such a name", "make", "-", "documents/Dictionaries")
works("a folder of one's own in documents", lambda: gone("documents/Mine"), "delete", "documents/Mine"); works("a folder with a book and its reading data goes whole", lambda: has("books/Whole/w.sdr/page") and gone("documents/Whole"), "move", "documents/Whole", "books/Whole")
works("a book moves with its reading data", lambda: has("books/My book.azw3", "books/My book.sdr/page") and gone("documents/My book.sdr", "documents/My book.azw3"), "move", "documents/My book.azw3", "books/My book.azw3")
works("and is renamed with it", lambda: has("books/B.azw3", "books/B.sdr/page") and gone("books/My book.sdr"), "move", "books/My book.azw3", "books/B.azw3"); works("only capital letters", lambda: has("books/b.azw3"), "move", "books/B.azw3", "books/b.azw3")
write(US + "/books/a.pdf"); works("another book uses the data too: it stays when one is deleted", lambda: gone("books/a.pdf") and has("books/a.sdr/page", "books/a.epub"), "delete", "books/a.pdf")
write(US + "/books/a.pdf"); works("  and both have it after a move", lambda: has("books/a.sdr/page", "books/a.epub", "pictures/a.pdf", "pictures/a.sdr/page"), "move", "books/a.pdf", "pictures/a.pdf")
write(US + "/pictures/z.sdr/page", "other"); refused("another book's reading data is there already", "move", "books/a.epub", "pictures/z.epub"); works("a book is deleted with it", lambda: gone("books/a.epub", "books/a.sdr"), "delete", "books/a.epub")

# folders made here
fresh(); works("New folder at the top", lambda: has("Trip") and remembered() == ["Made", "Trip"], "make", "-", "Trip"); works("  can be used", lambda: has("Trip/b.epub"), "copy", "books/b.epub", "Trip/b.epub")
works("  its new name is remembered", lambda: has("Tour/b.epub") and remembered() == ["Made", "Tour"], "move", "Trip", "Tour"); works("  moved away it is forgotten", lambda: has("books/Tour") and remembered() == ["Made"], "move", "Tour", "books/Tour"); works("  and deleted too", lambda: gone("Made") and remembered() == [], "delete", "Made")
refused("a folder comes to the top by moving", "move", "books/Shelf", "Shelf")
for name in ("kterm.old/x", "kterm", "Dashboard", "fonts", "KOReader2/x", "..", "a/b", "x."): refused("New folder with the name " + name, "make", "-", name)
remember("Made"); os.makedirs(US + "/Made"); refused("a program's name for a made folder", "move", "Made", "KUAL/x"); refused("  ", "move", "Made", "Voice")
remember("Made", "Gone"); run("tidy"); ok("a folder that is gone is forgotten", remembered() == ["Made"]); os.makedirs(US + "/Gone"); write(US + "/Gone/run"); refused("  and what has its name later is protected", "delete", "Gone/run")
remember("Made", "Gone2"); write(T + "/root/proc/mounts", ""); run("tidy"); ok("not while a computer has the drive", remembered() == ["Made", "Gone2"]); refused("and then nothing is changed at all", "delete", "books/b.epub"); write(T + "/root/proc/mounts", "/dev/loop/0 /mnt/base-us vfat rw 0 0\n")
for what, text in (("damaged", line("Made")[3:]), ("another name in it", line("Made").replace("\tMade", "\tkterm")), ("a program's name with a good checksum", line("kterm")), ("a path in it", line("../us/kterm") + line("kterm/bin")), ("without checksums", "Made\nkterm\n"), ("empty", ""), ("not text", "\0\1\2\n\t\n"), ("a file in place of the folder", line("note.txt"))):
    write(LIST, text); refused("the list, " + what, "delete", "Made" if "kterm" not in text and "note" not in text else "note.txt" if "note" in text else "kterm/cover.png")
os.remove(LIST); refused("the list is missing", "make", "-", "Made/x"); works("books still works then", lambda: gone("books/b.epub"), "delete", "books/b.epub")
remember("Made"); shutil.rmtree(IK + "/state"); os.chmod(IK, 0o500); r = run("make", "-", "Not kept"); os.chmod(IK, 0o755); ok("a new folder that cannot be remembered is not made", gone("Not kept") and r.stdout == "done 1\n")

# what is listed
fresh(); shown = run("list", US).stdout.splitlines(); ok("Files lists: %s" % shown, sorted(shown) == sorted(["fixed books", "fixed documents", "free Made", "fixed pictures", "fixed Wallpapers", "free screenshot_1.png"]))
every = run("list", US, "all").stdout.splitlines(); ok("with system files, each with a lock", all("locked " + n in every for n in PROGRAMS + ["note.txt", "other.png"]) and "free Made" in every)
inside = run("list", US + "/documents").stdout.splitlines(); ok("documents: %s" % inside, inside == ["free Lonely", "free Mine", "free Mixed", "free Whole", "free My book.azw3"])
shutil.rmtree(T); sys.exit(bool(failed))
